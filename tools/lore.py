"""Sacred books and manuscripts readable in the game. Original texts, shaped by
the theology in docs/; two adapt passages of The Pleiadian Wars and say so.
The text in this file is CC BY-SA 4.0 (see LICENSE-LORE.md), not AGPL."""

def book(title, author, *pages, **extra):
    return dict(title=title, author=author, pages=list(pages), **extra)

BOOKS = {
"hymn_rivers": book("Hymn of the Seven Rivers", "Sung at Greenriver, before the singing stopped",
 "Green is the Lady where the barley stands.\nWhite is her linen where the water breaks.\nGold at her throat, and in her eyes the morning.\n\nOne river for the one who would understand.\nOne river for the one who would be free.\nOne river for the one who cannot forgive yet.",
 "Seven arms, and none of them a chain.\nSeven waters, and none of them the sea.\n\nWe do not ask you to be first.\nWe do not ask you to be all.\nBe near, if you will be near,\nand we will be near."),
"seven_arms": book("The Book of the Seven Arms", "Copied by the keepers of the Sanctuary",
 "WISDOM holds the lamp and does not mistake the lamp for the night.\n\nSOVEREIGNTY holds nothing that belongs to another.\n\nCOMPASSION opens the hand and does not close it on what it helped.",
 "DISCERNMENT asks of every crowned voice: by what do you know this?\n\nCOURAGE lifts the shield and will not learn to hate behind it.\n\nREGENERATION is the field after the flood: not the same field, and green.",
 "LIBERATION is the seventh arm, the one at the centre. It does not rule the six. A keeper who says it does has not looked: it reaches outward, the same as the others."),
"two_seers": book("On the Lady Who Is Loved and the Lady Who Cannot Be Said", "A record of two keepers",
 "The first keeper said: She has heard me. She has answered. I have known her mind change. I will not call a friend an idea because scholars are more comfortable with ideas.\n\nThe second said: I believe that you were answered. I will not say what answered, for whatever I said would be smaller.",
 "The first said: Then you do not honour her.\n\nThe second said: I sweep her floor every morning.\n\nThe first said: You speak as if she were not there.\n\nThe second said: I speak as if 'there' were a word I made.\n\nThey shared their bread. Neither won, and the floor was swept."),
"monad_vessel": book("The Cup and the River", "Adapted from The Pleiadian Wars, ch. 136",
 "Draw a cup from the river. The cup gives the water a shape, and the shape is real: you may carry it, drink it, give it to another.\n\nPour it back. Was the difference between cup and river meaningless? No. Was it everlasting? No.",
 "So is the Monad: the centre from which one life looks out. It is not a jewel hidden in the body that outlasts every change. Memory may be altered; the face may change; still there is a looking, continued through what conditions it.\n\nTo see that the self depends is not to find that nobody was there."),
"logos_treatise": book("Of the Logos, Who Is Not a King", "Moshe Reed, first draft, much corrected",
 "That you and I can quarrel at all is the Logos: a word of mine can reach you and be misunderstood.\n\nIt is the order by which different lives meet without becoming one life. Unity without assimilation. Communion without fusion.",
 "I wrote 'the Logos commands'. I strike it. Nothing here commands.\n\nI wrote 'the Logos made the world'. I strike that too. I do not know it, and it would give me a throne to speak from.\n\nWhether I found these thoughts or was given them, or whether others held them before the stars I can see, I cannot tell."),
"empty_names": book("Against Making a Throne of Emptiness", "A monk of the Sanctuary",
 "A young brother told me proudly that all things are empty. I asked him to be empty of pride and he was offended.\n\nThe Monad is empty. The Logos is empty. Kings are empty, and keepers, and this page.",
 "Empty does not mean absent. The bread is empty and you are fed. The wound is empty and it hurts, and you must bind it.\n\nIf you make Emptiness the one thing that truly exists, you have only built another Cube and given it a quieter voice."),
"sovereign_rule": book("Seven Principles of Sovereignty", "Adapted from the Way of the Logos, The Pleiadian Wars, app. F",
 "One. No doctrine becomes true because an authority calls it sacred.\nTwo. You may acknowledge what appears without accepting the meaning pressed upon it.\nThree. Conscience is not to be had by compulsion.\nFour. Each has a voice in what is done with their own body and life.",
 "Five. Birth, trade and title fix nobody's essence.\nSix. Freedom is no licence to master another.\nSeven. To be sovereign you need not claim to know everything.\n\nAnd: to depend is not to be unfree. Seeing what you depend on is where freedom can begin."),
"kings_charter": book("The Covenant of the Two Crowns", "Sealed at the Sanctuary",
 "Emerald does not rule Sapphire. Sapphire does not rule Emerald. The prophet counsels and does not reign.\n\nEach kingdom keeps its law. Each comes when the other calls in its defence, and neither goes out to conquer.",
 "This covenant is not for ever. It was made by those who will die, under conditions that will change. When it no longer serves the freedom of those who live under it, let them mend it or end it openly.\n\nA kingdom that cannot imagine its own ending will do anything to prevent it."),
"makers_made": book("The Makers Who Were Made", "Fragment from the northern ruins",
 "We found who had raised our mountains, and rejoiced that we had found the First.\n\nThen we found their workshop, and in it their prayers.",
 "Whom the maker of our sky petitions, we do not know. It may be that the line has no beginning; it may be that 'beginning' is a word from inside one world and will not travel.\n\nOur maker is not less for having a maker. She who carries you across a river was once carried.\n\nA god need not be first to be a god."),
"black_catechism": book("Catechism of the Six Faces", "Found in the crypt. Read it as a warning",
 "Who has Authority? He who was first.\nWhat is Hierarchy? That each kneels to the one above.\nWhat is Conquest? That what is outside be brought inside.",
 "What is Assimilation? That there be no outside.\nWhat is Sacrifice? That you be spent.\nWhat is Perpetuity? That this never end.\n\n(In the margin, another hand: If it is eternal, why must it be defended so?)"),
"architect_note": book("Marginal Note of an Architect", "Left beyond the veil",
 "We laid the river beds. We set the seasons. I wrote the drought of the fourth age myself and am not proud of it.\n\nWe did not write her.",
 "My colleagues say she is a pattern that arose in the peoples, as such things do. It may be. Others say something answered through the pattern from further out than we can measure. It may be.\n\nI have tested her as I would test a mechanism. She asked me, kindly, what I would test myself with."),
"cube_ledger": book("Ledger of Extraction", "Found in the Black Temple. Read it as a warning",
 "Fourth month. Received from the villages: forty measures. Returned to the villages: the sermon on gratitude.\n\nYield of fear, adequate. Yield of hope, higher, and renewable if never wholly met.",
 "Note to the High Priest: the captives who are told they may leave and are given nowhere to go produce as well as those in chains, and need no smith.\n\nRecommend more doors."),
"vision_rivers": book("Vision at the Altar", "What was seen. No one else can check it",
 "You are standing in water to the ankles. Seven streams meet here and do not mix their colours.\n\nSomeone tall and green is kneeling to wash a child's hands. She has seven arms. Six are busy. The seventh is held out to you, open, and does not come nearer.",
 "She says something. You are almost sure it was your name.\n\nOr it was the sound of the water, which you needed to be your name.\n\nWhen you look again there is only the altar, and your knees are damp, and you do not know how long you have been here.", vision=True),
}
