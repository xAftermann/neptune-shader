# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# What the compiler really gets to see of a source: the preprocessor on its own, for compile.py --all.
# Two sources with the same key are the same program to a compiler, so one of them is enough.

import re

NAME = re.compile(r"[A-Za-z_]\w*")
CONST = re.compile(r"const (?:int|float) (\w+)(?= =)")


class Unsure(Exception):
    """A form that this file does not know. The caller has to compile the source without a shortcut."""


def reduce(lines, options):
    """Key of a source, and the names of the options that can change it.

    The key holds the living lines. A #define only counts when a living line needs it, the same goes for the options
    that are constants. An option that no condition asked for and no living line uses cannot change anything."""
    text = re.sub(r"/\*.*?\*/|//[^\n]*", lambda m: "\n" * m[0].count("\n") if m[0][1] == "*" else "", "\n".join(lines), flags=re.S)
    if "\\\n" in text:
        raise Unsure("line goes on")
    macros, bodies, asked, used, out = {}, {}, set(), set(), []
    # One entry for every open #if: does the outside live, was a branch already taken, does this branch live
    open_ifs = []
    alive = True

    def value(expression):
        expression = re.sub(r"\bdefined\s*(?:\(\s*(\w+)\s*\)|(\w+))", lambda m: look(m[1] or m[2]), expression)
        for _ in range(16):
            changed = NAME.sub(replace, expression)
            if changed == expression:
                break
            expression = changed
        if not re.fullmatch(r"[\d\s()!&|<>=+\-*/%]*", expression) or not expression.strip():
            raise Unsure(expression)
        expression = re.sub(r"!(?!=)", " not ", expression.replace("&&", " and ").replace("||", " or "))
        return bool(eval(expression.replace("/", "//").strip(), {"__builtins__": {}}))

    def look(name):
        asked.add(name)
        return " 1 " if name in macros else " 0 "

    def replace(match):
        name = match[0]
        asked.add(name)
        if name.startswith(("GL_", "__")) or name not in macros or macros[name] is None:
            raise Unsure(name)
        return f" {macros[name]} "

    for line in text.split("\n"):
        line = line.strip()
        if not line:
            continue
        if line[0] != "#":
            if alive:
                constant = CONST.match(line)
                if constant and constant[1] in options:
                    bodies.setdefault(constant[1], []).append(line.split("=", 1)[1])
                    out.append((constant[1], line))
                else:
                    used.update(NAME.findall(line))
                    out.append((None, line))
            continue
        word, rest = re.match(r"#\s*(\w*)\s*(.*)", line).groups()
        if word in ("if", "ifdef", "ifndef"):
            now = alive and (value(rest) if word == "if" else (look(rest) == " 1 ") == (word == "ifdef"))
            open_ifs.append([alive, now])
            alive = now
        elif word == "elif":
            outside, taken = open_ifs[-1]
            alive = outside and not taken and value(rest)
            open_ifs[-1][1] = taken or alive
        elif word == "else":
            outside, taken = open_ifs[-1]
            alive = outside and not taken
            open_ifs[-1][1] = True
        elif word == "endif":
            alive = open_ifs.pop()[0]
        elif not alive:
            continue
        elif word == "define":
            name, brackets, body = re.match(r"(\w+)(\([^)]*\))?\s*(.*)", rest).groups()
            macros[name] = None if brackets else body
            bodies.setdefault(name, []).append(body)
            out.append((name, line))
        elif word in ("version", "extension", "pragma"):
            out.append((None, line))
        else:
            raise Unsure(line)
    if open_ifs:
        raise Unsure("#endif")
    waiting = list(used)
    while waiting:
        for body in bodies.get(waiting.pop(), ()):
            new = set(NAME.findall(body)) - used
            used |= new
            waiting += new
    return "\n".join(line for name, line in out if name is None or name in used), (asked | used) & set(options)
