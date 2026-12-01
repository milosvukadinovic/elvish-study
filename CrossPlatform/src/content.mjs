export const lessons = {
    Quenya: [
        ["q-vowels", "Vowels and spelling", "An acute accent lengthens a vowel. A final ë is pronounced. The letter c sounds like k.",
            "Which spelling shows a long vowel?", ["ë", "é", "e"], "é"],
        ["q-plural", "Noun plurals", "Elen means star. Its usual plural adds -i, while elda adds -r.",
            "Which is the usual plural of elen?", ["eldar", "elenion", "eleni"], "eleni"],
        ["q-article", "Articles and noun phrases", "I marks a definite noun, as in i taurë, the forest.",
            "Which means the forest?", ["taurë", "i taurë", "mí taurë"], "i taurë"],
        ["q-case", "Case and relationships", "Elenion is the genitive plural of elen.",
            "What can elenion mean?", ["of stars", "towards a star", "a star"], "of stars"],
        ["q-reading", "Read a short phrase", "In elen síla, elen is the subject and síla describes what it is doing.",
            "How would you gloss elen síla?", ["of the stars", "a star shines", "star-kindler"], "a star shines"],
    ],
    Sindarin: [
        ["s-digraphs", "Consonant pairs", "Th, dh, ch, and ph can each represent a single consonant.",
            "Which pair represents one consonant at the end of rath?", ["ra", "at", "th"], "th"],
        ["s-plural", "Noun plurals", "The plural of mellon changes a vowel inside the noun.",
            "Which is a documented plural of mellon?", ["melloni", "mellyn", "mellonir"], "mellyn"],
        ["s-mutation", "Soft mutation", "In some settings an initial consonant changes. Tolkien recorded mellon and its mutated form vellon.",
            "Which base word would you look up for vellon?", ["gil", "mellon", "mellyn"], "mellon"],
        ["s-article", "Compare the articles", "A late Sindarin article, e, can appear with soft mutation.",
            "Which late construction means the friend?", ["a Elbereth", "mellyn", "e vellon"], "e vellon"],
        ["s-reading", "Read an invocation", "In a Elbereth Gilthoniel, a marks direct address.",
            "What is the role of a?", ["direct address", "plural ending", "past tense"], "direct address"],
    ],
};

export const examples = {
    Quenya: { passage: "elen síla", gloss: "a star shines", entry: "2420229959",
        guide: "An acute accent lengthens a vowel. Say c as k and pronounce final ë. Two-syllable words generally stress the first syllable.",
        audio: "407reel-a-namarie", recording: "Namárië",
        reference: "https://eldamo.org/intro-quenya/eldamo-intro-quenya-02.html" },
    Sindarin: { passage: "a Elbereth Gilthoniel", gloss: "O Elbereth, Star-kindler", entry: "1965399323",
        guide: "Say th as in thin, dh as in this, and ch as in loch. Try saying ee with rounded lips for y.",
        audio: "407reel-b-elbereth-gilthoniel", recording: "A Elbereth Gilthoniel",
        reference: "https://eldamo.org/content/words/word-4127298049.html" },
};

export const starters = {
    Quenya: ["1319998893", "2401626913", "2353256327"],
    Sindarin: ["60902367", "2964964287", "3071271425"],
};
