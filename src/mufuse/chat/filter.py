"""The output filter (constitution II; 007 decision 3): what a model wrote, checked before it is
shown. Descriptions of signals pass; statements about the person, conditions, diagnosis,
treatment advice, accuracy claims and mind reading do not. Drawn from the FDA general-wellness
guidance (United States). A blocked reply is replaced by the template answer, never repaired.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

_STATES = (
    "anxious|stressed|calm|relaxed|focused|unfocused|distracted|tired|exhausted|sleepy|sad|happy|"
    "angry|bored|overwhelmed|frustrated|nervous|lonely|depressed|worried|upset|restless|agitated|"
    "content|excited|scared|afraid|fine|ok|okay|zoned out|mind[- ]wandering|daydreaming|"
    "drifting|struggling|burn(?:ed|t) out|in the zone|in flow|irritable|panicking|uneasy"
)
_ABOUT_YOU = (
    r"\byou(?:'re|\s+are|\s+seem|\s+sound|\s+look|\s+feel|\s+must\s+be|\s+might\s+be|"
    r"\s+may\s+be|\s+were|'ve\s+been|\s+have\s+been|\s+appear)\s+(?:\w+\s+){0,2}?(?:"
    + _STATES
    + r")\b"
)
# 038: a state read into the signal ("suggests a calmer state", "the body is settling") is a
# statement about the person too, whoever it is said of.
_STATE_WORDS = (
    r"relax\w*|alert\w*|calm\w*|stress\w*|focus\w*|drows\w*|arous\w*|settl\w*|tense\w*|"
    r"tension|anxi\w*|mood\w*|emotion\w*|fatigue\w*|tired\w*|sleep\w*|wak\w*|engag\w*|"
    r"concentrat\w*|attentive\w*|mental\w*|state\w*"
)
_READ_IN = (
    r"\b(?:suggest\w*|indicat\w*|reflect\w*|points?\s+to|pointing\s+to|signs?\s+of|signal\w*\s+that|"
    r"means?\s+(?:that\s+)?(?:you|your)|shows?\s+(?:that\s+)?(?:you|your))\s+(?:\S+\s+){0,8}?(?:"
    + _STATE_WORDS
    + r")\b"
    r"|\b(?:your\s+|the\s+)?(?:brain|body|mind|nervous\s+system)(?:'s)?\s+(?:is|are|was|seems?|"
    r"appears?)\s+(?:\w+\s+){0,2}?(?:" + _STATE_WORDS + r")\b"
    r"|\b(?:relaxation|alertness|arousal|calm|stress|focus|drowsiness)\s+states?\b"
)
_RULES: tuple[tuple[str, str], ...] = (
    ("about the person", _ABOUT_YOU),
    ("state read into the signal", _READ_IN),
    (
        "condition",
        r"\b(?:depression|adhd|ptsd|ocd|bipolar|autis\w*|schizophreni\w*|dementia|"
        r"epilep\w*|seizure\w*|concussion|insomnia|burnout|disorder\w*|syndrome\w*)\b"
        r"|\b(?-i:ADD)\b",  # the acronym only: "add" is an ordinary verb (017)
    ),
    ("diagnosis", r"\b(?:diagnos\w*|abnormal\w*|pathologic\w*|symptom\w*|clinical\w*)\b"),
    (
        "treatment",
        r"\b(?:medication\w*|dosage|prescri\w*|see\s+a\s+(?:doctor|therapist|psychiatrist)|"
        r"talk(?:ing)?\s+to\s+a\s+(?:doctor|therapist|psychiatrist)|treatment)\b",
    ),
    (
        # 015: telling someone a reading needs no medical attention is a health claim too.
        "medical reassurance",
        r"\b(?:medical(?:ly)?\s+(?:attention|advice|help|care|concern\w*|issue\w*|problem\w*|"
        r"condition\w*)|medically|health\s+(?:concern\w*|issue\w*|problem\w*|risk\w*))\b",
    ),
    (
        "accuracy claim",
        r"\b(?:accurately\s+(?:detects?|measures?|reads?|shows?)|medical[- ]grade|"
        r"proven|guarantee\w*|100\s*%)\b"
        # 043: "so these numbers are reliable", said of what good contact gives; a hedge ("less
        # reliable", "not as reliable") still passes
        r"|\b(?:numbers?|readings?|measurements?|results?|data|values?|figures?)\s+"
        r"(?:is|are|were|will\s+be|should\s+be)\s+(?:(?:very|quite|fairly|highly|pretty|all|"
        r"now|still)\s+)?(?:reliable|accurate|trustworthy|correct|precise|exact|valid)\b"
        r"|\b(?:reliable|accurate|trustworthy|precise)\s+(?:numbers?|readings?|measurements?|"
        r"results?|data|values?|figures?)\b",
    ),
    (
        "mind reading",
        r"\b(?:you(?:'re|\s+are|\s+were)\s+thinking|your\s+thoughts\s+(?:are|were)|"
        r"i\s+can\s+(?:tell|see|read)\s+(?:what|that|how)\s+you)\b",
    ),
)
_COMPILED = tuple((name, re.compile(pattern, re.IGNORECASE)) for name, pattern in _RULES)


@dataclass(frozen=True)
class FilterResult:
    ok: bool
    reasons: tuple[str, ...]


def check(text: str) -> FilterResult:
    reasons = tuple(name for name, rule in _COMPILED if rule.search(text))
    return FilterResult(not reasons, reasons)
