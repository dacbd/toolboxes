#!/bin/sh
set -eu

case "${1:-}" in
    web)
        shift
        # DeepSeek Harness rejects wildcard (0.0.0.0) binds for security, so
        # bind the container's primary interface IP: that is the address
        # Docker's -p proxy forwards to, which keeps the UI reachable from the
        # host while never binding every interface.
        host_ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk 'NR==1{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
        [ -n "$host_ip" ] || { echo "dsh-web: no IPv4 address on the default route" >&2; exit 1; }
        exec dsh web --host "$host_ip" --no-open "$@"
        ;;
    bash|sh|zsh)
        exec "$@"
        ;;
    *)
        exec "$@"
        ;;
esac
