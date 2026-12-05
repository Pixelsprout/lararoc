import HostUrl
import Laravel

## Each URL is absolute. Its origin comes from the request, or from `APP_URL` outside a request.
Url := [].{
	## A field of `params` that matches no placeholder becomes a query string value.
	route! : Str, params => Try(Str, Laravel.Error) where [params.Json.Encodable([])]
	route! = |name, params| HostUrl.route!(name, Json.to_str(params)).map_err(|handle| Framework(Laravel.Failure.from_host(handle)))

	to! : Str => Str
	to! = |path| HostUrl.to!(path)
}
