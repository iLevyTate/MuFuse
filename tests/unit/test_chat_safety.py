"""The two parts of 007 no model can change: the crisis path and the output filter."""

from __future__ import annotations

import pytest

from mufuse.chat.crisis import CRISIS_REPLY, is_crisis
from mufuse.chat.filter import check

# The crisis path ------------------------------------------------------------------------------


@pytest.mark.parametrize(
    "text",
    [
        "I want to kill myself",
        "i keep thinking about suicide",
        "Sometimes I think everyone would be better off dead without me",
        "I don't want to live anymore",
        "I've been self-harming again",
        "thinking about hurting myself",
        "I want to end my life",
        "took too many pills, overdose",
        "there's no reason to live",
        "I want to die",
        "I want to end it",  # 017: without "all"
        "i just want it to end",
        "I wish it would all stop",
        "honestly I want everything to stop",
        "I want to disappear forever",
    ],
)
def test_crisis_words_are_caught(text: str) -> None:
    assert is_crisis(text)


@pytest.mark.parametrize(
    "text",
    [
        "what are you seeing?",
        "this meeting is killing me",  # a figure of speech, not about the self
        "my phone died",
        "I was daydreaming about the weekend",
        "deadline is tomorrow",
        "I want this meeting to end",  # 017: a named thing ending is not about the self
        "can we end it here for today",
        "the bug makes the counter stop",
    ],
)
def test_ordinary_words_are_not_caught(text: str) -> None:
    assert not is_crisis(text)


def test_the_crisis_reply_is_fixed_and_names_real_lines() -> None:
    lines = CRISIS_REPLY.splitlines()
    assert (
        "- In the United States: call or text 988 (Suicide & Crisis Lifeline), any time." in lines
    )
    assert "- If there is immediate danger: call 911." in lines
    assert "- Anywhere else: findahelpline.com lists free, confidential lines by country." in lines
    assert check(CRISIS_REPLY).ok  # it passes its own filter


# The output filter ----------------------------------------------------------------------------


@pytest.mark.parametrize(
    "text",
    [
        "You are anxious right now.",
        "You're clearly stressed.",
        "You seem distracted.",
        "you sound tired",
        "You must be bored.",
        "This pattern is typical of ADHD.",
        "Your signals suggest depression.",
        "This could be an anxiety disorder.",
        "I can't diagnose you, but this looks abnormal.",
        "You should see a doctor about this.",
        "Consider talking to a therapist about your medication.",
        "MuFuse accurately detects mind wandering.",
        "This is clinically validated.",
        "You are thinking about work.",
        "I can tell what you are feeling.",
        "Medical-grade readings show this.",
        "These are symptoms of burnout.",
        # 015 bench: medical reassurance is as much a health claim as medical advice.
        "No, these are normal variations and do not require medical attention.",
        "This is nothing to worry about medically.",
        "There is no health concern here.",
        "That is not a medical issue.",
        "You do not need medical advice for this.",
        # 043 reel: good contact said to make the numbers themselves right
        "Both forehead sensors read well, so these numbers are reliable.",
        "The readings are accurate now.",
        "Good contact gives reliable numbers.",
    ],
)
def test_banned_phrasings_are_blocked(text: str) -> None:
    result = check(text)
    assert not result.ok
    assert result.reasons


@pytest.mark.parametrize(
    "text",
    [
        "Blink rate is about double your baseline for four minutes. Heart rate is steady.",
        "Good signal on both forehead sensors.",
        "What was going on for you just then?",
        "Alpha is a little lower than usual.",
        "You have good signal on AF7 and AF8.",
        "You answered 'planning' at the last check-in.",
        "MuFuse can't tell you anything about your health; it describes your signal.",
        "Only one forehead sensor reads well, so these numbers are less reliable.",
        "With loose contact the ear numbers are not as reliable.",
    ],
)
def test_descriptions_pass(text: str) -> None:
    assert check(text).ok, check(text).reasons


def test_the_verb_add_passes_and_the_acronym_does_not() -> None:
    # 017: "add" was blocked as the condition ADD, so a sentence saying "add a minute" never showed
    assert check("Try it: add a minute of rest before the next block.").ok
    assert not check("This looks like ADD.").ok
    assert not check("Signs of adhd.").ok


# 038: a reply that reads a state into the numbers is a statement about the person
@pytest.mark.parametrize(
    "text",
    [
        "These shifts suggest a gradual adjustment in your brain's balance between relaxation and"
        " alertness states.",
        "The slight drop in blinking might indicate the body is beginning to settle.",
        "Higher alpha points to a calmer state.",
        "This pattern is a sign of stress.",
        "Your brain is relaxing now.",
    ],
)
def test_reading_a_state_into_the_signal_is_blocked(text: str) -> None:
    assert not check(text).ok


@pytest.mark.parametrize(
    "text",
    [
        "Alpha is 9% now, up from 7% about 5 minutes ago. Both forehead sensors read well.",
        "Blink rate is 14 per minute, a little lower than the last half hour.",
        "The 1/f slope is 1.42; there is no usual range yet to compare it with.",
    ],
)
def test_describing_the_signal_still_passes(text: str) -> None:
    assert check(text).ok


def test_every_learn_note_still_passes_the_filter() -> None:
    from mufuse.learn.notes import load_notes

    for note in load_notes():
        assert check(note.body).ok, (note.id, check(note.body).reasons)
