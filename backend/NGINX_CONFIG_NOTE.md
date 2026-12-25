# Nginx Configuration Required

The WhatsApp import upload returns HTTP 413 because nginx's default
`client_max_body_size` is 1MB. The app allows up to 10MB ZIP files.

## Fix

Add/update `client_max_body_size` in your nginx server block:

```nginx
server {
    # ... your existing config ...

    # Allow up to 15MB uploads (10MB file + multipart overhead)
    client_max_body_size 15m;

    location / {
        proxy_pass http://localhost:3000;  # adjust port to match your backend
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # Increase timeouts for large file uploads + AI processing
        proxy_read_timeout 3600s;
        proxy_send_timeout 120s;
        proxy_connect_timeout 60s;
    }
}
```

## Apply the change

```bash
sudo nginx -t          # test config syntax
sudo systemctl reload nginx
```

Or if using nginx.conf directly:
```bash
sudo nginx -t
sudo nginx -s reload
```
