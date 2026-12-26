"""Build data/emoji.txt from Unicode's emoji list and CLDR's English keywords."""

import json
import re
import sys
import urllib.request

LIST = "https://unicode.org/Public/17.0.0/emoji/emoji-test.txt"
CLDR = "https://raw.githubusercontent.com/unicode-org/cldr-json/48.0.0/cldr-json"
GROUPS = {
    "Smileys & Emotion": "Smileys & People", "People & Body": "Smileys & People",
    "Animals & Nature": "Animals & Nature", "Food & Drink": "Food & Drink", "Activities": "Activity",
    "Travel & Places": "Travel & Places", "Objects": "Objects", "Symbols": "Symbols", "Flags": "Flags",
}
SYMBOLS = {
    "Arrows": "→ right arrow next|← left arrow back|↑ up arrow|↓ down arrow|↔ left right arrow both|↕ up down arrow|↗ up right arrow external|↘ down right arrow|↙ down left arrow|↖ up left arrow|⇒ double right arrow implies|⇐ double left arrow|⇔ double left right arrow equivalent|↩ return arrow undo|↪ forward arrow redo|⟳ clockwise arrow refresh reload|⟲ counterclockwise arrow undo|➜ heavy right arrow",
    "Currency": "$ dollar usd|€ euro eur|£ pound gbp sterling|¥ yen yuan jpy cny|¢ cent|₿ bitcoin btc crypto|₹ rupee inr india|₩ won krw korea|₽ ruble rub|₺ lira try turkey|₴ hryvnia uah ukraine|₫ dong vnd vietnam|₪ shekel ils israel|฿ baht thb thailand|₱ peso php|₦ naira ngn|¤ currency sign",
    "Math": "± plus minus|× multiply times|÷ divide|≠ not equal|≈ approximately almost equal|≤ less than or equal|≥ greater than or equal|∞ infinity|√ square root|∑ sum sigma|∏ product|∫ integral|∂ partial derivative|∆ delta change|π pi|µ micro mu|Ω ohm omega|° degree temperature|‰ per mille|½ one half|⅓ one third|¼ one quarter|¾ three quarters|² squared superscript two|³ cubed superscript three|¹ superscript one|∈ element of|∉ not element of|∩ intersection|∪ union|⊂ subset|∅ empty set|∀ for all|∃ there exists|∴ therefore|¬ not|∧ and|∨ or",
    "Punctuation": "– en dash|— em dash|… ellipsis dots|• bullet point|· middle dot|“ left double quote|” right double quote|‘ left single quote|’ right single quote apostrophe|« left guillemet quote|» right guillemet quote|„ low double quote|¿ inverted question mark|¡ inverted exclamation mark|§ section|¶ paragraph pilcrow|† dagger|‡ double dagger|© copyright|® registered trademark|™ trademark tm|№ numero number|✓ check mark tick yes|✗ cross mark no|★ filled star|☆ empty star|● filled circle|○ empty circle|■ filled square|□ empty square|▲ up triangle|▼ down triangle|▶ right triangle play|◀ left triangle|◆ filled diamond|◇ empty diamond|♥ heart suit|♠ spade suit|♣ club suit|♦ diamond suit|♪ music note|♫ music notes",
    "Keys": "⌘ command key cmd|⌥ option key alt|⇧ shift key|⌃ control key ctrl|⏎ return key enter|⌫ delete key backspace|⌦ forward delete key|⇥ tab key|⎋ escape key esc|⇪ caps lock key|␣ space key|⏏ eject key|⌤ enter key|⇞ page up key|⇟ page down key|↖︎ home key|↘︎ end key",
}


def fetch(url):
    with urllib.request.urlopen(url) as reply:
        return reply.read().decode()


def bare(text):
    return text.replace("\ufe0f", "")


words = {}
for part in ("annotations-full/annotations", "annotations-derived-full/annotationsDerived"):
    data = json.loads(fetch(f"{CLDR}/cldr-{part}/en/annotations.json"))
    for glyph, entry in next(iter(data.values()))["annotations"].items():
        words[bare(glyph)] = entry.get("default", [])

rows, light, group = [], {}, ""
for line in fetch(LIST).splitlines():
    if line.startswith("# group: "):
        group = line[9:]
        continue
    match = re.match(r"[0-9A-F ]+; fully-qualified +# (\S+) E(\d+)\.(\d) (.+)", line)
    if not match or group == "Component":
        continue
    glyph, major, minor, name = match.groups()
    tones = re.findall("[\U0001f3fb-\U0001f3ff]", glyph)
    if tones:
        if set(tones) == {"\U0001f3fb"}:
            light.setdefault(bare(glyph).replace("\U0001f3fb", ""), glyph)
        continue
    rows.append((glyph, name, GROUPS[group], int(major + minor)))

out = []
for glyph, name, title, version in rows:
    known = set(re.findall(r"\w+", name.lower()))
    extra = [w for w in words.get(bare(glyph), []) if w.lower() not in known and w.lower() != name.lower()]
    out.append("\t".join((glyph, name, title, light.get(bare(glyph), ""), str(version), " ".join(extra))))
for title, entries in SYMBOLS.items():
    for entry in entries.split("|"):
        glyph, name = entry.split(" ", 1)
        out.append("\t".join((glyph, name, title, "", "0", "symbol")))
sys.stdout.write("\n".join(out) + "\n")
