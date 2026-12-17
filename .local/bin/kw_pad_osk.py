"""The on-screen keyboard kw-pad-desktop drives: layout, the selected key, word suggestions and the
state it pushes to the shell (~/.config/quickshell/osk/Osk.qml), which only draws it."""
import bisect
import json
import re
from collections.abc import Callable
from pathlib import Path

from evdev import ecodes as e

# hermitdave/FrequencyWords en_50k (CC-BY-SA 4.0): "word count" per line, most used first.
WORDS_FILE = Path.home() / ".local/share/kw-pad/en_50k.txt"
# norvig.com/ngrams count_2w.txt trimmed to "word<TAB>top three followers" (dictionary words only).
NEXT_FILE = Path.home() / ".local/share/kw-pad/next_words.tsv"
LEARNED_FILE = Path.home() / ".local/state/kw-pad/learned.json"
PAIRS_FILE = Path.home() / ".local/state/kw-pad/learned_pairs.json"
SUGGESTIONS = 3


def k(label: str, code: int, shifted: str = "", w: float = 1, act: str = "", icon: str = "") -> dict:
    return {"l": label, "code": code, "s": shifted or label.upper(), "w": w, "act": act, "icon": icon}


def chars(text: str, codes: list[int], shifted: str) -> list[dict]:
    return [k(c, code, s) for c, code, s in zip(text, codes, shifted)]


# US keycodes: with the Arabic layout active the same keys type Arabic, as on the laptop keyboard.
LAYOUT = [
    chars("1234567890", [e.KEY_1, e.KEY_2, e.KEY_3, e.KEY_4, e.KEY_5, e.KEY_6, e.KEY_7, e.KEY_8, e.KEY_9,
                         e.KEY_0], "!@#$%^&*()")
    + [k("", e.KEY_BACKSPACE, "", 1.5, "backspace", "osk-backspace")],
    chars("qwertyuiop-", [e.KEY_Q, e.KEY_W, e.KEY_E, e.KEY_R, e.KEY_T, e.KEY_Y, e.KEY_U, e.KEY_I, e.KEY_O,
                          e.KEY_P, e.KEY_MINUS], "QWERTYUIOP_"),
    chars("asdfghjkl'", [e.KEY_A, e.KEY_S, e.KEY_D, e.KEY_F, e.KEY_G, e.KEY_H, e.KEY_J, e.KEY_K, e.KEY_L,
                         e.KEY_APOSTROPHE], 'ASDFGHJKL"')
    + [k("", e.KEY_ENTER, "", 1.5, "enter", "osk-enter")],
    [k("", 0, "", 1.5, "shift", "osk-shift")]
    + chars("zxcvbnm,./", [e.KEY_Z, e.KEY_X, e.KEY_C, e.KEY_V, e.KEY_B, e.KEY_N, e.KEY_M, e.KEY_COMMA, e.KEY_DOT,
                           e.KEY_SLASH], "ZXCVBNM<>?"),
    [k("@", e.KEY_2, "@", 1, "shiftkey"), k("space", e.KEY_SPACE, "space", 8, "space"),
     k("?", e.KEY_SLASH, "?", 1, "shiftkey"), k("", 0, "", 1.5, "hide", "osk-hide")],
]
KEY_CODES = sorted({key["code"] for row in LAYOUT for key in row if key["code"]} | {e.KEY_LEFTSHIFT})
CHAR_CODES = {key["l"]: key["code"] for row in LAYOUT for key in row if len(key["l"]) == 1 and not key["act"]}
WORD_CHAR = re.compile(r"[A-Za-z']")
SENTENCE_END = set(".!?\n")


def load_json(path: Path) -> dict[str, int]:
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def save_json(path: Path, data: dict[str, int]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data))


class Words:
    def __init__(self) -> None:
        self.count: dict[str, int] = {}
        try:
            for line in WORDS_FILE.open():
                word, n = line.split()
                if re.fullmatch(r"[a-z]+('[a-z]+)?", word):
                    self.count[word] = int(n)
        except (OSError, ValueError):
            pass
        self.sorted = sorted(self.count)
        self.starters = sorted(self.count, key=lambda w: -self.count[w])[:SUGGESTIONS]
        self.next: dict[str, list[str]] = {}
        try:
            for line in NEXT_FILE.open():
                if not line.startswith("#") and "\t" in line:
                    word, follow = line.rstrip("\n").split("\t")
                    self.next[word] = follow.split(",")
        except OSError:
            pass
        self.learned = load_json(LEARNED_FILE)
        self.pairs = load_json(PAIRS_FILE)

    def suggest(self, prefix: str, prev: str) -> list[str]:
        """Completions of the word being typed, or with nothing typed yet the likely next word.
        His own words and word pairs come first, then the common ones."""
        p = prefix.lower()
        follow = self.next.get(prev, [])
        mine = sorted((k.split(" ")[1] for k in self.pairs if k.split(" ")[0] == prev),
                      key=lambda w: -self.pairs[f"{prev} {w}"])
        if not p:
            ranked = mine + follow + (self.starters if not prev else [])
            return list(dict.fromkeys(ranked))[:SUGGESTIONS]
        candidates = [w for w in self.learned if w.startswith(p)]
        i = bisect.bisect_left(self.sorted, p)
        while i < len(self.sorted) and self.sorted[i].startswith(p):
            candidates.append(self.sorted[i])
            i += 1
        ranked = sorted(set(candidates), key=lambda w: (
            -self.pairs.get(f"{prev} {w}", 0), follow.index(w) if w in follow else len(follow),
            -self.learned.get(w, 0), -self.count.get(w, 0)))
        return ranked[:SUGGESTIONS]

    def learn(self, word: str, prev: str) -> None:
        # Dictionary words only, so a password typed through the keyboard never lands on disk.
        if (len(word) < 2 and word not in ("i", "a")) or word not in self.count:
            return
        self.learned[word] = self.learned.get(word, 0) + 1
        save_json(LEARNED_FILE, self.learned)
        if prev in self.count:
            key = f"{prev} {word}"
            self.pairs[key] = self.pairs.get(key, 0) + 1
            save_json(PAIRS_FILE, self.pairs)


class Keyboard:
    """Row -1 is the suggestion strip; rows 0-4 are LAYOUT."""

    def __init__(self, tap: Callable[..., None], push: Callable[[str], None]) -> None:
        self.tap, self.push = tap, push
        self.words = Words()
        self.open = False
        self.row, self.col = 2, 4
        self.shift = False
        self.word = ""
        self.prev = ""  # the last finished word; empty at the start of a sentence
        self.tick = 0

    def suggestions(self) -> list[str]:
        return [re.sub(r"^i(?=$|')", "I", w) for w in self.words.suggest(self.word, self.prev)]

    def send(self) -> None:
        if self.row < 0:
            # The strip changes length as he types: keep the selection on it, else drop to the numbers.
            n = len(self.suggestions())
            self.row, self.col = (-1, min(self.col, n - 1)) if n else (0, self.col)
        rows = [[{"l": key["s"] if self.shift else key["l"], "w": key["w"],
                  "icon": (f"{key['icon']}-on" if key["act"] == "shift" and self.shift else key["icon"]),
                  "fn": bool(key["act"]) and key["act"] not in ("shiftkey",),
                  "lit": key["act"] == "shift" and self.shift} for key in row] for row in LAYOUT]
        self.push(json.dumps({"open": self.open, "rows": rows, "sugg": self.suggestions(),
                              "sel": [self.row, self.col], "tick": self.tick}, ensure_ascii=False))

    def set_open(self, open_: bool) -> None:
        self.open = open_
        self.shift = False
        self.word = ""
        self.prev = ""
        if self.row < 0:
            self.row, self.col = 0, 0
        self.send()

    def _centre(self, row: int, col: int) -> float:
        if row < 0:
            n = max(1, len(self.suggestions()))
            return (col + 0.5) * 11.5 / n - 11.5 / 2
        widths = [key["w"] for key in LAYOUT[row]]
        return sum(widths[:col]) + widths[col] / 2 - sum(widths) / 2

    def _rows(self) -> list[int]:
        return ([-1] if self.suggestions() else []) + list(range(len(LAYOUT)))

    def _width(self, row: int) -> int:
        return len(self.suggestions()) if row < 0 else len(LAYOUT[row])

    def move(self, dx: int, dy: int) -> None:
        rows = self._rows()
        if self.row not in rows:
            self.row, self.col = 0, 0
        if dy:
            x = self._centre(self.row, self.col)
            self.row = rows[(rows.index(self.row) + dy) % len(rows)]
            self.col = min(range(self._width(self.row)), key=lambda c: abs(self._centre(self.row, c) - x))
        else:
            self.col = (self.col + dx) % self._width(self.row)
        self.send()

    def _type(self, char: str, code: int, shifted: bool) -> None:
        self.tap(e.KEY_LEFTSHIFT, code) if shifted else self.tap(code)
        if WORD_CHAR.fullmatch(char):
            self.word += char
            return
        word = self.word.lower()
        if word:
            self.words.learn(word, self.prev)
            self.prev = word
        if char in SENTENCE_END:
            self.prev = ""
        self.word = ""

    def press(self) -> None:
        self.tick += 1
        if self.row < 0:
            self.accept(self.col)
            return
        key = LAYOUT[self.row][self.col]
        match key["act"]:
            case "hide":
                self.set_open(False)
                return
            case "shift":
                self.toggle_shift()
                return
            case "backspace":
                self.backspace()
                return
            case "enter":
                self.enter()
                return
            case "space":
                self.space()
                return
        upper = self.shift and key["s"] != key["l"]
        self._type(key["s"] if upper else key["l"], key["code"], upper or key["act"] == "shiftkey")
        self.shift = False  # one letter, like a phone keyboard
        self.send()

    def repeatable(self) -> bool:
        """A held on this key types it again and again: letters, symbols, space and backspace."""
        return self.row >= 0 and LAYOUT[self.row][self.col]["act"] in ("", "shiftkey", "space", "backspace")

    def toggle_shift(self) -> None:
        self.shift = not self.shift
        self.send()

    def backspace(self) -> None:
        self.tap(e.KEY_BACKSPACE)
        self.word = self.word[:-1]
        self.send()

    def space(self) -> None:
        self._type(" ", e.KEY_SPACE, False)
        self.send()

    def enter(self) -> None:
        self._type("\n", e.KEY_ENTER, False)
        self.send()

    def accept(self, i: int) -> None:
        sugg = self.suggestions()
        if not 0 <= i < len(sugg):
            return
        rest = sugg[i][len(self.word):]
        for c in rest:
            if c in CHAR_CODES:
                self.tap(CHAR_CODES[c])
            elif c.lower() in CHAR_CODES:
                self.tap(e.KEY_LEFTSHIFT, CHAR_CODES[c.lower()])
        self.word += rest
        self.space()  # the selection stays on the strip, now holding the next-word guesses
