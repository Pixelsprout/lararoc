import pf.Test
import Factories

Tests := [].{
	all : List(Test)
	all = [
		Factories.count_creates_a_list,
		Factories.the_next_test_sees_no_row,
	]
}
