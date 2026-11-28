# Eight little-endian bytes on stdout. Keep the escaped octets as text until
# printf writes them, since a shell variable cannot hold a zero byte.
write_u64() (
    word=$1
    octets=$(printf '\\0%03o' \
        "$((word & 255))" "$((word >> 8 & 255))" \
        "$((word >> 16 & 255))" "$((word >> 24 & 255))" \
        "$((word >> 32 & 255))" "$((word >> 40 & 255))" \
        "$((word >> 48 & 255))" "$((word >> 56 & 255))")
    printf '%b' "$octets"
)

# Both compiler requests and standalone UART readers use this outer frame.
write_frame() {
    write_u64 "$1"
    write_u64 "$(wc -c < "$2")"
    cat "$2"
}
