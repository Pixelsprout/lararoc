import HostUrl
import Laravel

## Each URL is absolute. Its origin comes from the request, or from `APP_URL` outside a request.
Url := [].{
	## A field of `params` that matches no placeholder becomes a query string value.
	route! : Str, params => Try(Str, Laravel.Error) where [params.Json.Encodable([])]
	route! = |name, params| match HostUrl.route!(name, Json.to_str(params)) {
		Ok(url) => Ok(url)
		Err(message) => Err(Framework(Laravel.Failure.{ message }))
	}

	to! : Str => Str
	to! = |path| HostUrl.to!(path)
}
