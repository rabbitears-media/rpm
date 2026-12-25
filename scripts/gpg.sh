# shellcheck shell=bash
# Sourced: imports the private key in file $1 into a throwaway keyring and
# sets GNUPGHOME to it and FINGERPRINT to the key's.
gpg_import() {
    GNUPGHOME=$(mktemp -d)
    export GNUPGHOME
    trap 'rm -rf "$GNUPGHOME"' EXIT
    gpg --batch --quiet --import "$1"
    FINGERPRINT=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "fpr" { print $10; exit }')
    [ -n "$FINGERPRINT" ] || { echo "no secret key in $1" >&2; return 1; }
}
