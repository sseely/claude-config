#!/usr/bin/env python3
"""PreToolUse hook: send two kinds of Bash grep to ast-grep instead.

Blocks, once, a grep or rg that looks for one named call (`foo(`) or reads one
definition by guessing its length (`function foo` with -A), and names the
ast-grep command to use. ast-grep skips comments and strings, and knows where a
definition ends. Advice alone did not work: nudge-search-tool.py never sees
searches made through Bash, and no nudge it gave was followed.

Every replacement is run first, and the block happens only if it found
something. Plausible ast-grep patterns often match nothing (`foo($$$)` finds no
calls in C), so an unchecked suggestion would be worse than the grep. All other
searches, and any error, let the command through.

on-call: blocks are counted in logs/hook-events.jsonl (hook gate-code-search).
To switch it off, remove it from PreToolUse in settings.json. Runbook: this
comment.
"""
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _hooklib import log_deny, log_error  # noqa: E402

HOOK_NAME = "gate-code-search"
STATE_DIR = Path(__file__).resolve().parent.parent / ".runtime" / HOOK_NAME
STATE_MAX_AGE = 24 * 3600
PROBE_TIMEOUT = 3
SHORT_RESULT = 40  # lines always worth reading, however few were asked for
MAX_WALK = 5000  # files looked at to learn a directory's languages
BLOCK_EXIT = 2

TOKENS = re.compile(
    r"""'[^']*'|"(?:\\.|[^"\\])*"|\\.|[<>]&\d?|&>|&&|\|\||[;&\n|]|[^'"\;&\n|<>]+|[<>]|['"\\]""",
    re.S)
SEPARATORS = frozenset(["&&", "||", ";", "&", "\n"])
QUIET = re.compile(r"\s*2>\s*/dev/null|\s*2>&1")
SHELL_SYNTAX = re.compile(r"[$`*?<>{}()\[\]]")  # outside the quoted pattern
PAGERS = frozenset(["head", "tail", "cut", "cat"])

NO_VALUE_FLAGS = {"grep": frozenset("nrREHhsPFw"), "rg": frozenset("nHsPFw")}
RG_FILTERS = frozenset(["-t", "--type", "-g", "--glob"])
RG_TYPES = {"ts": "*.ts", "js": "*.js", "py": "*.py", "java": "*.java",
            "c": "*.c"}
KEYWORDS = "function|class|interface|enum|type|def|record"
DEFINITION = re.compile(
    r"\^?\s*(?:(?:export|default|abstract|async|public|private|static)\s+)*"
    rf"({KEYWORDS})\s+(?P<name>\w+)(?P<end>\\b|\\?\()?")
CALL = re.compile(
    r"(?P<start>\\b)?(?P<dot>\\?\.)?(?P<name>[A-Za-z_]\w*)\\?\(")
NOT_CALLS = frozenset(
    ["if", "for", "while", "switch", "catch", "return", "function", "def"])

SUFFIXES = {
    "ts": "ts", "mts": "ts", "cts": "ts", "tsx": "tsx", "js": "js",
    "mjs": "js", "cjs": "js", "jsx": "js", "py": "python", "java": "java",
    "c": "c", "h": "c"}

_JS_DEFS = {"function": ["function_declaration",
                         "generator_function_declaration"],
            "class": ["class_declaration"]}
_TS_DEFS = {"function": [*_JS_DEFS["function"], "function_signature"],
            "class": ["class_declaration", "abstract_class_declaration"],
            "interface": ["interface_declaration"],
            "enum": ["enum_declaration"],
            "type": ["type_alias_declaration"]}
# C is absent: `struct foo` there is usually a use, not a definition.
DEFINITION_KINDS = {
    "js": _JS_DEFS, "ts": _TS_DEFS, "tsx": _TS_DEFS,
    "python": {"def": ["function_definition"], "class": ["class_definition"]},
    "java": {k: [f"{k}_declaration"]
             for k in ("class", "interface", "enum", "record")}}
_TS_NAMED = [*_TS_DEFS["function"], "method_definition", "method_signature",
             "abstract_method_signature"]
_JS_IDS = ["identifier", "property_identifier"]


@dataclass(frozen=True)
class CallShape:
    """How one grammar spells a call, and a definition of the same name."""
    call: str
    callee: str
    definers: list[str]
    names: list[str]
    name_field: str = "name"


_TS_SHAPE = CallShape("call_expression", "function", _TS_NAMED, _JS_IDS)
CALL_SHAPES = {
    "js": CallShape("call_expression", "function",
                    [*_JS_DEFS["function"], "method_definition"], _JS_IDS),
    "ts": _TS_SHAPE,
    "tsx": _TS_SHAPE,
    "python": CallShape("call", "function",
                        ["function_definition", "class_definition"],
                        ["identifier"]),
    "java": CallShape("method_invocation", "name", ["method_declaration"],
                      ["identifier"]),
    "c": CallShape("call_expression", "function", ["function_declarator"],
                   ["identifier"], "declarator")}


@dataclass
class Search:
    tool: str
    recursive: bool = False
    whole_word: bool = False
    after: int = 0
    includes: list[str] = field(default_factory=list)
    words: list[str] = field(default_factory=list)  # pattern, then paths


def split_segments(cmd: str) -> list[str]:
    """Split on ; & && || and newlines, but not inside quotes."""
    segments = [""]
    for token in TOKENS.findall(cmd):
        if token in SEPARATORS:
            segments.append("")
        else:
            segments[-1] += token
    return [s.strip() for s in segments]


def split_stages(segment: str) -> list[str]:
    stages = [""]
    for token in TOKENS.findall(segment):
        if token == "|":
            stages.append("")
        else:
            stages[-1] += token
    return [s.strip() for s in stages]


def read_flag(search: Search, token: str, rest: list[str]) -> bool:
    """Apply one flag. False when it changes what the output means."""
    if token.startswith("--include="):
        search.includes.append(token.split("=", 1)[1])
        return True
    if search.tool == "rg" and token in RG_FILTERS and rest:
        value = rest.pop(0)
        search.includes.append(RG_TYPES.get(value, value))
        return True
    if re.fullmatch(r"-A\d*", token):
        count = token[2:] or (rest.pop(0) if rest else "")
        search.after = int(count) if count.isdigit() else 0
        return count.isdigit()
    search.recursive |= bool(set(token) & set("rR"))
    search.whole_word |= "w" in token
    return set(token[1:]) <= NO_VALUE_FLAGS[search.tool]


def parse_search(stage: str) -> Search | None:
    """Read a grep or rg command, or None for what we do not translate."""
    try:
        tokens = shlex.split(QUIET.sub("", stage))
    except ValueError:
        return None
    if not tokens or tokens[0] not in NO_VALUE_FLAGS:
        return None
    search = Search(tokens.pop(0))
    while tokens:
        token = tokens.pop(0)
        if not token.startswith("-"):
            search.words.append(token)
        elif not read_flag(search, token, tokens):
            return None
    if search.tool == "rg":
        search.recursive = True
        search.words += ["."] if len(search.words) == 1 else []
    return search if is_plain(search) else None


def is_plain(search: Search) -> bool:
    """A pattern, literal paths, and no file filter beyond an extension."""
    return (len(search.words) > 1
            and not any(SHELL_SYNTAX.search(p) for p in search.words[1:])
            and all(re.fullmatch(r"\*\.\w+", i) for i in search.includes))


def walk_languages(directory: str) -> set[str] | None:
    """Languages under a directory, or None when it is too big to tell."""
    found, seen = set(), 0
    for _, dirs, files in os.walk(directory):
        dirs[:] = [d for d in dirs if d[0] != "." and d != "node_modules"]
        seen += len(files)
        if seen > MAX_WALK:
            return None
        found |= {language(f) for f in files} - {None}
    return found


def language(name: str) -> str | None:
    return SUFFIXES.get(name.rpartition(".")[2].lower())


def languages(search: Search, cwd: str) -> list[str]:
    """Languages to search; empty when any path is not supported code."""
    found: set[str | None] = {language(i) for i in search.includes}
    for path in search.words[1:]:
        full = os.path.join(cwd, os.path.expanduser(path))
        if os.path.isfile(full):
            found.add(language(path))
        elif not (os.path.isdir(full) and search.recursive):
            return []
        elif not search.includes:
            found |= walk_languages(full) or {None}
    return [] if None in found else sorted(found)  # type: ignore[type-var]


def kinds(names: list[str]) -> str:
    return ", ".join(f"{{kind: {n}}}" for n in names)


def definition_rule(lang: str, found: re.Match, whole: bool) -> str | None:
    """Like grep, `function foo` also matches fooBar unless it is bounded."""
    wanted = DEFINITION_KINDS.get(lang, {}).get(found[1])
    end = "$" if whole or found["end"] else ""
    return wanted and (f"any: [{kinds(wanted)}], "
                       f"has: {{field: name, regex: ^{found['name']}{end}}}")


def call_rule(lang: str, found: re.Match, whole: bool) -> str:
    """Like grep, `foo(` also matches myfoo( unless it is bounded."""
    shape, name = CALL_SHAPES[lang], found["name"]
    whole = whole or bool(found["start"])
    method_only = bool(found["dot"]) and shape.callee == "function"
    before = "[.>]" if method_only else "(^|[.>])" if whole else ""
    call = (f'{{kind: {shape.call}, has: {{field: {shape.callee}, '
            f'regex: "{before}{name}$"}}}}')
    if found["dot"]:
        return f"any: [{call}]"
    if lang == "c":  # the grammar keeps a macro body as plain text
        call += f', {{kind: preproc_arg, regex: "{name}[(]"}}'
    return (f"any: [{call}, {{any: [{kinds(shape.names)}], "
            f"regex: {'^' if whole else ''}{name}$, "
            f"inside: {{field: {shape.name_field}, "
            f"any: [{kinds(shape.definers)}]}}}}]")


def rules(search: Search, langs: list[str]) -> list[str]:
    """One ast-grep rule per language, or none if this is not our case."""
    pattern = search.words[0]
    if (found := DEFINITION.fullmatch(pattern)) and search.after:
        build = definition_rule
    elif (found := CALL.fullmatch(pattern)) and found["name"] not in NOT_CALLS:
        build = call_rule
    else:
        return []
    bodies = [(lang, build(lang, found, search.whole_word)) for lang in langs]
    return [f"{{id: {found['name']}, language: {lang}, message: $M, "
            f"rule: {{pattern: $M, {body}}}}}" for lang, body in bodies if body]


def shell_path(path: str) -> str:
    """Quote a path, keeping a leading ~ for the shell to expand."""
    if path.startswith("~/"):
        return "~/" + shlex.quote(path[2:])
    return shlex.quote(path)


def read_segment(segment: str) -> Search | None:
    """The search in a grep segment whose output is only paged, if any."""
    stage, *rest = split_stages(segment)
    if any(r.split(None, 1)[0] not in PAGERS if r else True for r in rest):
        return None
    return parse_search(stage)


def translate(search: Search, cwd: str) -> str | None:
    """The ast-grep command for a search, or None to leave it to grep."""
    docs = rules(search, languages(search, cwd))
    if not docs:
        return None
    paths = " ".join(shell_path(p) for p in search.words[1:])
    text = "\n---\n".join(docs)
    return f"ast-grep scan --report-style short --inline-rules '{text}' {paths}"


def is_useful(command: str, cwd: str, asked: int) -> bool:
    """Run the replacement: it must match, and not print far more than asked."""
    argv = [os.path.expanduser(a) for a in shlex.split(command)]
    done = subprocess.run(argv, cwd=cwd, capture_output=True, text=True,
                          timeout=PROBE_TIMEOUT, check=False)
    return 0 < len(done.stdout.splitlines()) <= max(SHORT_RESULT, 2 * asked)


def replacements(cmd: str, cwd: str) -> list[tuple[str, str]]:
    """(grep segment, ast-grep command) for each search worth replacing."""
    if not re.search(r"\b(grep|rg) ", cmd) or "<<" in cmd:
        return []
    found = []
    for segment in split_segments(cmd):
        if segment.startswith("cd "):
            target = segment[3:].strip().strip("'\"")
            cwd = os.path.join(cwd, os.path.expanduser(target))
            if not os.path.isdir(cwd):  # also any $VAR or option we can't read
                break
        elif (search := read_segment(segment)) and (
                new := translate(search, cwd)) and is_useful(
                    new, cwd, search.after):
            found.append((segment, new))
    return found


def first_time(session: str, segment: str) -> bool:
    """Record the block; False if this session was already sent back once."""
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    for old in STATE_DIR.iterdir():
        if time.time() - old.stat().st_mtime > STATE_MAX_AGE:
            old.unlink(missing_ok=True)
    key = hashlib.sha256(f"{session}\0{segment}".encode()).hexdigest()
    try:
        (STATE_DIR / key).touch(exist_ok=False)
    except FileExistsError:
        return False
    return True


def message(found: list[tuple[str, str]]) -> str:
    parts = [f"{new}\n(replaces: {old})" for old, new in found]
    return "\n\n".join([
        "Run this instead of the text search. It was just tested here and finds the "
        "code: calls without comment and string matches, and definitions in "
        "full rather than cut off at -A lines.", *parts,
        "The rest of your command did not run either, so include it again. "
        "Repeat the text search only if you need matches in comments or strings."])


def check(event: dict) -> str | None:
    cmd = event["tool_input"]["command"]
    cwd, session = event.get("cwd") or os.getcwd(), event["session_id"]
    found = [pair for pair in replacements(cmd, cwd)
             if first_time(session, pair[0])]
    return message(found) if found else None


def main() -> int:
    try:
        reason = check(json.load(sys.stdin))
    except Exception as e:  # fail open: never stop a command over our bug
        log_error(HOOK_NAME, e)
        return 0
    if not reason:
        return 0
    log_deny(HOOK_NAME, "code search sent to ast-grep")
    print(reason, file=sys.stderr)
    return BLOCK_EXIT


if __name__ == "__main__":
    sys.exit(main())
