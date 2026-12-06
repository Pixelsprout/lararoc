app [application] { pf: platform "../../platform/main.roc" }

import pf.Application
import tests/Fakes

## Only the Fake tests, so that test.sh can run them two times and compare the values.
application : Application
application = Application.{
	tests: [Fakes.a_sentence_has_4_to_10_words, Fakes.a_paragraph_has_3_to_6_sentences],
}
