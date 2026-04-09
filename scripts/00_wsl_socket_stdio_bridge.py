#!/usr/bin/env python3
import socket
import sys
import threading


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: 00_wsl_socket_stdio_bridge.py <port>", file=sys.stderr)
        return 2

    port = int(sys.argv[1])
    upstream = socket.create_connection(("127.0.0.1", port))

    def stdin_to_socket() -> None:
        try:
            while True:
                chunk = sys.stdin.buffer.read1(65536)
                if not chunk:
                    break
                upstream.sendall(chunk)
        finally:
            try:
                upstream.shutdown(socket.SHUT_WR)
            except OSError:
                pass

    def socket_to_stdout() -> None:
        try:
            while True:
                chunk = upstream.recv(65536)
                if not chunk:
                    break
                sys.stdout.buffer.write(chunk)
                sys.stdout.buffer.flush()
        finally:
            try:
                upstream.shutdown(socket.SHUT_RD)
            except OSError:
                pass

    sender = threading.Thread(target=stdin_to_socket, daemon=True)
    receiver = threading.Thread(target=socket_to_stdout, daemon=True)
    sender.start()
    receiver.start()
    sender.join()
    receiver.join()
    upstream.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())