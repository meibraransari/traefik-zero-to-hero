package demo_header_plugin

import (
	"context"
	"net/http"
)

// Config holds the user-defined settings passed from dynamic_conf/*.yml or Docker labels.
type Config struct {
	RequestHeaders  map[string]string `json:"requestHeaders,omitempty"`
	ResponseHeaders map[string]string `json:"responseHeaders,omitempty"`
}

// CreateConfig returns the default plugin configuration when Traefik initializes the middleware.
func CreateConfig() *Config {
	return &Config{
		RequestHeaders:  make(map[string]string),
		ResponseHeaders: make(map[string]string),
	}
}

// HeaderStamper is a custom Traefik HTTP middleware plugin.
type HeaderStamper struct {
	next            http.Handler
	name            string
	requestHeaders  map[string]string
	responseHeaders map[string]string
}

// New creates a new middleware instance wired into Traefik's request chain.
func New(ctx context.Context, next http.Handler, config *Config, name string) (http.Handler, error) {
	return &HeaderStamper{
		next:            next,
		name:            name,
		requestHeaders:  config.RequestHeaders,
		responseHeaders: config.ResponseHeaders,
	}, nil
}

// ServeHTTP runs for every matching request before/around forwarding to the backend service.
func (h *HeaderStamper) ServeHTTP(rw http.ResponseWriter, req *http.Request) {
	for k, v := range h.requestHeaders {
		req.Header.Set(k, v)
	}
	for k, v := range h.responseHeaders {
		rw.Header().Set(k, v)
	}

	h.next.ServeHTTP(rw, req)
}
