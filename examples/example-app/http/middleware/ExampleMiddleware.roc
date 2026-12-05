import pf.Laravel
import pf.Middleware
import pf.Next
import pf.Request
import pf.Response

ExampleMiddleware := [].{
	middleware : Middleware
	middleware = Middleware.new(handle!)

	handle! : Request, Next => Try(Response, Laravel.Error)
	handle! = |request, next| Ok(next.run!(request))
}
