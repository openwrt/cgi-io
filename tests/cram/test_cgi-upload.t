check that cgi-upload is producing expected results:

  $ [ -n "$BUILD_BIN_DIR" ] && export PATH="$BUILD_BIN_DIR:$PATH"
  $ ln -sf $BUILD_BIN_DIR/cgi-io $BUILD_BIN_DIR/cgi-upload
  $ export CONTENT_TYPE="multipart/form-data; boundary=XX"

  $ field() {
  >   printf '%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' --XX "$1" "$2"
  > }

  $ form() {
  >   field sessionid 0123
  >   field filename "$1"
  >   [ $# -lt 2 ] || field filemode "$2"
  >   field filedata "some data"
  >   printf '%s\r\n' --XX--
  > }

  $ upload() {
  >   rm -f upload.txt
  >   "$@" cgi-upload < request | sed -n 's/.*"message": "\(.*\)",$/\1/p'
  >   [ ! -e upload.txt ] || echo "$(stat -c %a upload.txt) $(cat upload.txt)"
  > }

  $ for mode in 600 644 0755 4644 2644 1644 7777; do
  >   form upload.txt $mode > request; printf "$mode: "; \
  >   upload valgrind --quiet --leak-check=full; \
  > done
  600: 600 some data
  644: 644 some data
  0755: 755 some data
  4644: 644 some data
  2644: 644 some data
  1644: 644 some data
  7777: 777 some data

without a mode:

  $ form upload.txt > request
  $ upload valgrind --quiet --leak-check=full
  600 some data

with something else than an octal mode:

  $ for mode in "" 8 64x4 12345; do
  >   form upload.txt "$mode" > request; \
  >   upload valgrind --quiet --leak-check=full; \
  > done
  Invalid file mode
  Invalid file mode
  Invalid file mode
  Invalid file mode

without a file name, and with one that is too long:

  $ form "" 644 > request
  $ upload valgrind --quiet --leak-check=full
  File data without name

  $ form "$(printf %04096d 0)" 644 > request
  $ upload valgrind --quiet --leak-check=full
  Form field is too long

cgi-upload reads blocks of 4096 bytes, padding moves the end of the first one
to every byte of the form:

  $ form upload.txt 644 > form
  $ start=$(field padding "" | wc -c)
  $ for n in $(seq $(wc -c < form)); do
  >   field padding "$(printf "%0$((4096 - start - n))d" 0)" | cat - form > request; \
  >   upload; \
  > done | sort -u
  644 some data
