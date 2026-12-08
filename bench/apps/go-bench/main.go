// The basic-crud-go application with one more API route, GET /api/bench/posts.
// fetch.sh copies this file to cmd/bench/main.go in the checkout, so no file of the app changes.
package main

import (
	"app/bootstrap"

	laravel "go.laravel.com"
	"go.laravel.com/config"
	"go.laravel.com/db"
	"go.laravel.com/routing"
	"go.laravel.com/web"
)

type benchPost struct {
	ID    int64  `json:"id"`
	Title string `json:"title"`
}

func benchPosts(r *web.Request) *web.Response {
	posts, err := db.Select[benchPost](r, "SELECT id, title FROM posts WHERE deleted_at IS NULL ORDER BY id DESC LIMIT 10")
	if err != nil {
		return web.Fail(err)
	}
	return web.JSON(posts)
}

func main() {
	options := bootstrap.Options()
	api := options.Routes.API
	options.Routes.API = func(route *routing.Router, cfg *config.Config) {
		route.Get("/bench/posts", benchPosts)
		api(route, cfg)
	}
	laravel.Run(options)
}
