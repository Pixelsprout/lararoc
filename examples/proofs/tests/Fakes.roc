import pf.Fake
import pf.Laravel
import pf.Test

Fakes := [].{
	a_sentence_has_4_to_10_words : Test
	a_sentence_has_4_to_10_words = Test.new("a sentence has 4 to 10 words", |{}| {
		var $outside = []
		for _ in List.repeat({}, 50) {
			sentence = Fake.sentence!()
			words = sentence.split_on(" ").len()
			if words < 4 or words > 10 {
				$outside = $outside.append(sentence)
			}
		}
		expect_none("a sentence outside 4 to 10 words", $outside)
	})

	a_paragraph_has_3_to_6_sentences : Test
	a_paragraph_has_3_to_6_sentences = Test.new("a paragraph has 3 to 6 sentences", |{}| {
		var $outside = []
		for _ in List.repeat({}, 50) {
			paragraph = Fake.paragraph!()
			# A lorem word has no full stop, so each full stop ends one sentence.
			sentences = paragraph.split_on(".").len() - 1
			if sentences < 3 or sentences > 6 {
				$outside = $outside.append(paragraph)
			}
		}
		expect_none("a paragraph outside 3 to 6 sentences", $outside)
	})

	expect_none : Str, List(Str) -> Try({}, Laravel.Error)
	expect_none = |label, values| match values.first() {
		Ok(value) => Err(Framework(Laravel.Failure.from_message("${label}: ${value}")))
		Err(_) => Ok({})
	}
}
