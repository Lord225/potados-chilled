# RedstoneFUN deployment

Run `docker --context prod compose up --build -d` from the repo root.
The compiler binds to loopback. Nginx serves it at
`https://redstonefun.pl/potados/`.

The editor is public. Builds require a RedstoneFUN session. The compiler
checks the existing `/login` route with the player's session cookies.
RedstoneFUN handles sign-in and returns the player to `/potados/`.

Add these limits to Nginx's `http` block.

```nginx
limit_req_zone $binary_remote_addr zone=potados_builds:1m rate=10r/m;
limit_req_zone $binary_remote_addr zone=potados_pages:1m rate=20r/s;
limit_conn_zone $binary_remote_addr zone=potados_clients:1m;
```

Add these locations to the HTTPS server for `redstonefun.pl`.

```nginx
location = /potados {
    return 308 /potados/;
}

location ^~ /potados/ {
    limit_req zone=potados_pages burst=40 nodelay;
    limit_req_status 429;
    proxy_pass http://127.0.0.1:4175/;
    proxy_set_header Host redstonefun.pl;
    proxy_set_header Cookie "";
}

location = /potados/api/build {
    limit_req zone=potados_builds burst=3 nodelay;
    limit_req_status 429;
    limit_conn potados_clients 2;
    limit_conn_status 429;
    client_max_body_size 512k;
    client_body_timeout 5s;
    proxy_request_buffering off;
    proxy_http_version 1.1;
    proxy_pass http://127.0.0.1:4175/api/build;
    proxy_set_header Host redstonefun.pl;
}
```

Set `POTADOS_REDSTONEFUN_LOGIN_URL` to use an internal auth address.
The default is `https://redstonefun.pl/login`.
`REQUIRE_AUTH=false` skips sign-in for localhost builds. The public
RedstoneFUN address always checks the session.
