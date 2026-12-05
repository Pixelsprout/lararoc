import HostConsole
import Laravel

## The framework's inspiring quotes.
Inspiring := [].{

	## One quote at random, as "The quote. - Its author".
	quote! : () => Try(Str, Laravel.Error)
	quote! = || HostConsole.quote!({}).map_err(|handle| Framework(Laravel.Failure.from_host(handle)))
}
