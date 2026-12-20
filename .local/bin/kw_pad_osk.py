"""The on-screen keyboard kw-pad-desktop drives: layout, the selected key, word suggestions and the
state it pushes to the shell (~/.config/quickshell/osk/Osk.qml), which only draws it."""
import bisect
import json
import re
import subprocess
from collections.abc import Callable
from pathlib import Path

from evdev import ecodes as e

# hermitdave/FrequencyWords en_50k (CC-BY-SA 4.0): "word count" per line, most used first.
WORDS_FILE = Path.home() / ".local/share/kw-pad/en_50k.txt"
# norvig.com/ngrams count_2w.txt trimmed to "word<TAB>top three followers" (dictionary words only).
NEXT_FILE = Path.home() / ".local/share/kw-pad/next_words.tsv"
# The same list's ar_50k for the Arabic layout, and word pairs counted from Leipzig's ara_news_2020_100K.
AR_WORDS_FILE = Path.home() / ".local/share/kw-pad/ar_50k.txt"
AR_NEXT_FILE = Path.home() / ".local/share/kw-pad/next_words_ar.tsv"
STATE = Path.home() / ".local/state/kw-pad"
SUGGESTIONS = 3
AR_KEY = 11.5 / 12  # twelve Arabic letters fill the width of the English rows


def k(label: str, code: int, shifted: str = "", w: float = 1, act: str = "", icon: str = "") -> dict:
    return {"l": label, "code": code, "s": shifted or label.upper(), "w": w, "act": act, "icon": icon}


def chars(text: str, codes: list[int], shifted: str) -> list[dict]:
    return [k(c, code, s) for c, code, s in zip(text, codes, shifted)]


DIGITS = (chars("1234567890", [e.KEY_1, e.KEY_2, e.KEY_3, e.KEY_4, e.KEY_5, e.KEY_6, e.KEY_7, e.KEY_8, e.KEY_9,
                               e.KEY_0], "!@#$%^&*()")
          + [k("", e.KEY_BACKSPACE, "", 1.5, "backspace", "osk-backspace")])
EN = [
    DIGITS,
    chars("qwertyuiop-", [e.KEY_Q, e.KEY_W, e.KEY_E, e.KEY_R, e.KEY_T, e.KEY_Y, e.KEY_U, e.KEY_I, e.KEY_O,
                          e.KEY_P, e.KEY_MINUS], "QWERTYUIOP_"),
    chars("asdfghjkl'", [e.KEY_A, e.KEY_S, e.KEY_D, e.KEY_F, e.KEY_G, e.KEY_H, e.KEY_J, e.KEY_K, e.KEY_L,
                         e.KEY_APOSTROPHE], 'ASDFGHJKL"')
    + [k("", e.KEY_ENTER, "", 1.5, "enter", "osk-enter")],
    [k("", 0, "", 1.5, "shift", "osk-shift")]
    + chars("zxcvbnm,./", [e.KEY_Z, e.KEY_X, e.KEY_C, e.KEY_V, e.KEY_B, e.KEY_N, e.KEY_M, e.KEY_COMMA, e.KEY_DOT,
                           e.KEY_SLASH], "ZXCVBNM<>?"),
    [k("عربي", 0, "عربي", 1.5, "lang"), k("@", e.KEY_2, "@", 1, "shiftkey"),
     k("space", e.KEY_SPACE, "space", 5.5, "space"), k("?", e.KEY_SLASH, "?", 1, "shiftkey"),
     k("", 0, "", 1, "mic", "osk-mic"), k("", 0, "", 1.5, "hide", "osk-hide")],
]


def ar(text: str, codes: list[int], shifted: dict[str, str] | None = None) -> list[dict]:
    return [k(c, code, (shifted or {}).get(c, c), AR_KEY) for c, code in zip(text, codes)]


# The Arabic xkb layout (the laptop's second one) on the same keycodes, so its Shift keeps what an
# Arabic typist expects: Shift+ا أ, Shift+غ إ, Shift+ى آ, Shift+ن ،, Shift+ظ ؟.
AR = [
    DIGITS,
    ar("ضصثقفغعهخحجد", [e.KEY_Q, e.KEY_W, e.KEY_E, e.KEY_R, e.KEY_T, e.KEY_Y, e.KEY_U, e.KEY_I, e.KEY_O, e.KEY_P,
                        e.KEY_LEFTBRACE, e.KEY_RIGHTBRACE], {"غ": "إ"}),
    ar("شسيبلاتنمكط", [e.KEY_A, e.KEY_S, e.KEY_D, e.KEY_F, e.KEY_G, e.KEY_H, e.KEY_J, e.KEY_K, e.KEY_L,
                       e.KEY_SEMICOLON, e.KEY_APOSTROPHE], {"ا": "أ", "ن": "،"})
    + [k("", e.KEY_ENTER, "", AR_KEY, "enter", "osk-enter")],
    [k("", 0, "", AR_KEY * 2, "shift", "osk-shift")]
    + ar("ذئءؤرىةوزظ", [e.KEY_GRAVE, e.KEY_Z, e.KEY_X, e.KEY_C, e.KEY_V, e.KEY_N, e.KEY_M, e.KEY_COMMA, e.KEY_DOT,
                       e.KEY_SLASH], {"ى": "آ", "ظ": "؟"}),
    [k("EN", 0, "EN", 1.5, "lang"), k("،", e.KEY_K, "،", 1, "shiftkey"),
     k("مسافة", e.KEY_SPACE, "مسافة", 5.5, "space"), k("؟", e.KEY_SLASH, "؟", 1, "shiftkey"),
     k("", 0, "", 1, "mic", "osk-mic"), k("", 0, "", 1.5, "hide", "osk-hide")],
]
KEY_CODES = sorted({key["code"] for rows in (EN, AR) for row in rows for key in row if key["code"]}
                   | {e.KEY_LEFTSHIFT})


def char_keys(layout: list[list[dict]]) -> dict[str, tuple[int, bool]]:
    """Each character a layout types, and the key plus Shift that types it."""
    out: dict[str, tuple[int, bool]] = {}
    for row in layout:
        for key in row:
            if key["act"] in ("", "shiftkey"):
                out.setdefault(key["l"], (key["code"], key["act"] == "shiftkey"))
                out.setdefault(key["s"], (key["code"], True))
    return out


SENTENCE_END = set(".!?؟\n")
ALEF = str.maketrans("أإآ", "ااا")


class Lang:
    """One layout with its word list. Hyprland switches only the pad's own keyboard between the
    two xkb layouts, so the laptop keyboard keeps whatever it had."""

    def __init__(self, name: str, xkb: int, layout: list[list[dict]], words: "Words", word_char: str,
                 rtl: bool = False) -> None:
        self.name, self.xkb, self.layout, self.words, self.rtl = name, xkb, layout, words, rtl
        self.word_char = re.compile(word_char)
        self.keys = char_keys(layout)


def load_json(path: Path) -> dict[str, int]:
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def save_json(path: Path, data: dict[str, int]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data))


class Words:
    def __init__(self, words: Path, pattern: str, state: str, next_file: Path | None = None,
                 fold: Callable[[str], str] = str) -> None:
        # fold: what a typed prefix and a word must share to match (Arabic: any alef form for ا).
        self.fold = fold
        self.count: dict[str, int] = {}
        try:
            for line in words.open(encoding="utf-8"):
                word, n = line.split()
                if re.fullmatch(pattern, word):
                    self.count[word] = int(n)
        except (OSError, ValueError):
            pass
        self.sorted = sorted((fold(w), w) for w in self.count)
        self.starters = sorted(self.count, key=lambda w: -self.count[w])[:SUGGESTIONS]
        self.next: dict[str, list[str]] = {}
        try:
            for line in next_file.open(encoding="utf-8") if next_file else ():
                if not line.startswith("#") and "\t" in line:
                    word, follow = line.rstrip("\n").split("\t")
                    self.next[word] = follow.split(",")
        except OSError:
            pass
        self.learned_file = STATE / f"learned{state}.json"
        self.pairs_file = STATE / f"learned_pairs{state}.json"
        self.learned = load_json(self.learned_file)
        self.pairs = load_json(self.pairs_file)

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
        f = self.fold(p)
        candidates = [w for w in self.learned if self.fold(w).startswith(f)]
        i = bisect.bisect_left(self.sorted, (f, ""))
        while i < len(self.sorted) and self.sorted[i][0].startswith(f):
            candidates.append(self.sorted[i][1])
            i += 1
        ranked = sorted(set(candidates), key=lambda w: (
            -self.pairs.get(f"{prev} {w}", 0), follow.index(w) if w in follow else len(follow),
            p != f and not w.startswith(p), -self.learned.get(w, 0), -self.count.get(w, 0)))
        return ranked[:SUGGESTIONS]

    def learn(self, word: str, prev: str) -> None:
        # Dictionary words only, so a password typed through the keyboard never lands on disk.
        if (len(word) < 2 and word not in ("i", "a", "و")) or word not in self.count:
            return
        self.learned[word] = self.learned.get(word, 0) + 1
        save_json(self.learned_file, self.learned)
        if prev in self.count:
            key = f"{prev} {word}"
            self.pairs[key] = self.pairs.get(key, 0) + 1
            save_json(self.pairs_file, self.pairs)


class Keyboard:
    """Row -1 is the suggestion strip; rows 0-4 are the language's layout."""

    def __init__(self, tap: Callable[..., None], push: Callable[[str], None],
                 xkb: Callable[[int], None] = lambda _i: None) -> None:
        self.tap, self.push, self.xkb = tap, push, xkb
        self.langs = [
            Lang("en", 0, EN, Words(WORDS_FILE, r"[a-z]+('[a-z]+)?", "", NEXT_FILE), r"[A-Za-z']"),
            Lang("ar", 1, AR, Words(AR_WORDS_FILE, r"[\u0621-\u063A\u0641-\u064A]+", "_ar", AR_NEXT_FILE,
                                    fold=lambda w: w.translate(ALEF)), r"[\u0621-\u063A\u0641-\u064A]", rtl=True),
        ]
        self.lang = self.langs[0]
        self.open = False
        self.row, self.col = 2, 4
        self.shift = False
        self.word = ""
        self.prev = ""  # the last finished word; empty at the start of a sentence
        self.tick = 0
        # True while the screen is locked: what is typed is a password, so no suggestions and no learning.
        self.private: Callable[[], bool] = lambda: False

    @property
    def layout(self) -> list[list[dict]]:
        return self.lang.layout

    def suggestions(self) -> list[str]:
        if self.private():
            return []
        words = self.lang.words.suggest(self.word, self.prev)
        return words if self.lang.rtl else [re.sub(r"^i(?=$|')", "I", w) for w in words]

    def send(self) -> None:
        if self.row < 0:
            # The strip changes length as he types: keep the selection on it, else drop to the numbers.
            n = len(self.suggestions())
            self.row, self.col = (-1, min(self.col, n - 1)) if n else (0, self.col)
        rows = [[{"l": key["s"] if self.shift else key["l"], "w": key["w"],
                  "icon": (f"{key['icon']}-on" if key["act"] == "shift" and self.shift else key["icon"]),
                  "fn": bool(key["act"]) and key["act"] not in ("shiftkey",),
                  "lit": key["act"] == "shift" and self.shift} for key in row] for row in self.layout]
        self.push(json.dumps({"open": self.open, "rows": rows, "sugg": self.suggestions(), "rtl": self.lang.rtl,
                              "sel": [self.row, self.col], "tick": self.tick}, ensure_ascii=False))

    def set_open(self, open_: bool) -> None:
        self.open = open_
        self.shift = False
        self.word = ""
        self.prev = ""
        if self.row < 0:
            self.row, self.col = 0, 0
        # Closed, the pad's keyboard goes back to US so its shortcuts and arrows mean what they say.
        self.xkb(self.lang.xkb if open_ else 0)
        self.send()

    def switch_lang(self) -> None:
        self.lang = self.langs[(self.langs.index(self.lang) + 1) % len(self.langs)]
        self.xkb(self.lang.xkb)
        self.shift = False
        self.word = ""
        self.prev = ""
        self.row = min(self.row, len(self.layout) - 1)
        self.col = min(self.col, len(self.layout[self.row]) - 1)
        self.send()

    def _centre(self, row: int, col: int) -> float:
        if row < 0:
            n = max(1, len(self.suggestions()))
            if self.lang.rtl:
                col = n - 1 - col  # the first suggestion sits on the right
            return (col + 0.5) * 11.5 / n - 11.5 / 2
        widths = [key["w"] for key in self.layout[row]]
        return sum(widths[:col]) + widths[col] / 2 - sum(widths) / 2

    def _rows(self) -> list[int]:
        return ([-1] if self.suggestions() else []) + list(range(len(self.layout)))

    def _width(self, row: int) -> int:
        return len(self.suggestions()) if row < 0 else len(self.layout[row])

    def move(self, dx: int, dy: int) -> None:
        rows = self._rows()
        if self.row not in rows:
            self.row, self.col = 0, 0
        if dy:
            x = self._centre(self.row, self.col)
            self.row = rows[(rows.index(self.row) + dy) % len(rows)]
            self.col = min(range(self._width(self.row)), key=lambda c: abs(self._centre(self.row, c) - x))
        else:
            if self.row < 0 and self.lang.rtl:
                dx = -dx
            self.col = (self.col + dx) % self._width(self.row)
        self.send()

    def _type(self, char: str, code: int, shifted: bool) -> None:
        self.tap(e.KEY_LEFTSHIFT, code) if shifted else self.tap(code)
        if self.lang.word_char.fullmatch(char):
            self.word += char
            return
        word = self.word.lower()
        if word and not self.private():
            self.lang.words.learn(word, self.prev)
            self.prev = word
        if char in SENTENCE_END:
            self.prev = ""
        self.word = ""

    def press(self) -> None:
        self.tick += 1
        if self.row < 0:
            self.accept(self.col)
            return
        key = self.layout[self.row][self.col]
        match key["act"]:
            case "hide":
                self.set_open(False)
                return
            case "mic":
                # Dictation: press to start talking, press again to type what was said (kw-dictate).
                subprocess.Popen([str(Path.home() / ".local/bin/kw-dictate"), "toggle"], start_new_session=True)
                return
            case "lang":
                self.switch_lang()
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
        return self.row >= 0 and self.layout[self.row][self.col]["act"] in ("", "shiftkey", "space", "backspace")

    def on_edit_key(self) -> bool:
        """Space or backspace selected: these keep the quick repeat, letters wait longer."""
        return self.row >= 0 and self.layout[self.row][self.col]["act"] in ("space", "backspace")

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
        word = sugg[i]
        if word.lower().startswith(self.word.lower()):
            rest = word[len(self.word):]
        else:
            # An Arabic match that differs in its alef (typed ا, the word has أ): retype it whole.
            for _ in self.word:
                self.tap(e.KEY_BACKSPACE)
            self.word, rest = "", word
        for c in rest:
            key = self.lang.keys.get(c) or self.lang.keys.get(c.lower())
            if key:
                code, shifted = key
                shifted = shifted or (c != c.lower())
                self.tap(e.KEY_LEFTSHIFT, code) if shifted else self.tap(code)
        self.word += rest
        self.space()  # the selection stays on the strip, now holding the next-word guesses
