import pf.Test

PageChecks := [].{
	has_count_counts_the_items : Test
	has_count_counts_the_items = Test.new("has_count counts the items", |{}| {
		_ = Test.request("/checks/items").header("X-Inertia", "true").send!()
			.assert_inertia!(|page| page.has_count("items", 3))
		Ok({})
	})

	equals_reads_a_dotted_path : Test
	equals_reads_a_dotted_path = Test.new("equals reads a dotted path", |{}| {
		_ = Test.request("/checks/notes").header("X-Inertia", "true").send!()
			.assert_inertia!(|page| page.equals("note.title", "Groceries").equals("notes.data.0.id", 7.I64))
		Ok({})
	})
}
