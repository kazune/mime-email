setup() {
    mime_email="$BATS_TEST_DIRNAME/../bin/mime-email"
    mail_date='Mon, 22 Dec 2025 12:20:27 +0900'
    sender=(--from sender@example.com)
    recipient=(--to recipient@example.com)
    cd "$BATS_TEST_TMPDIR"
}

@test "prints exactly one version line without message generation utilities" {
    version="$(sed -n 's/^VERSION="\([^"]*\)"$/\1/p' "$mime_email")"
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-dev)?$ ]]
    printf 'mime-email %s\n' "$version" > expected.txt

    PATH= /bin/bash "$mime_email" --version < /dev/null > stdout.txt 2> stderr.txt

    cmp expected.txt stdout.txt
    [ ! -s stderr.txt ]
}

@test "matches the documented version to the command version" {
    run "$mime_email" --version

    [ "$status" -eq 0 ]
    IFS= read -r title < "$BATS_TEST_DIRNAME/../docs/contract.md"
    [ "$title" = "# mime-email CLI contract (${output#mime-email })" ]
}

@test "rejects mixing the version option with message arguments" {
    for position in first last; do
        args=(--version "${sender[@]}" "${recipient[@]}")
        if [[ "$position" == last ]]; then
            args=("${sender[@]}" "${recipient[@]}" --version)
        fi
        exit_status=0
        "$mime_email" "${args[@]}" < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *'unknown option: --version'* ]]
    done
}

@test "accepts version text as an option value and a literal body filename" {
    printf '%s\n' 'Literal body' > ./--version
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --subject --version -- --version

    [ "$status" -eq 0 ]
    [[ "$output" == *'LS12ZXJzaW9u'* ]]
    [[ "$output" == *$'\nLiteral body' ]]
}

@test "writes a plain MIME message from stdin" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --date "$mail_date" <<< "Hello"

    [ "$status" -eq 0 ]
    [ "$output" = "From:
    sender@example.com
To:
    recipient@example.com
Date: $mail_date
MIME-Version: 1.0
Content-Type: text/plain; charset=\"utf-8\"
Content-Transfer-Encoding: 8bit

Hello" ]
}

@test "reads a body file and emits recipient headers and encoded words" {
    printf '%s\n' 'File body' > 'body file.txt'
    run "$mime_email" --from 'Test User sender@example.com' "${recipient[@]}" \
        --to second@example.com --cc copy@example.com --bcc blind@example.com \
        --subject 'Hello world' 'body file.txt'

    [ "$status" -eq 0 ]
    [ "${lines[0]}" = 'From:' ]
    [ "${lines[1]}" = '    =?UTF-8?B?VGVzdCBVc2Vy?=' ]
    [ "${lines[2]}" = '    <sender@example.com>' ]
    [ "${lines[3]}" = 'To:' ]
    [ "${lines[4]}" = '    recipient@example.com,' ]
    [ "${lines[5]}" = '    second@example.com' ]
    [ "${lines[6]}" = 'Cc:' ]
    [ "${lines[7]}" = '    copy@example.com' ]
    [ "${lines[8]}" = 'Bcc:' ]
    [ "${lines[9]}" = '    blind@example.com' ]
    [ "${lines[10]}" = 'Subject:' ]
    [ "${lines[11]}" = '    =?UTF-8?B?SGVsbG8gd29ybGQ=?=' ]
    [ "${lines[16]}" = 'File body' ]
}

@test "folds each recipient header between addresses in argument order" {
    run "$mime_email" "${sender[@]}" \
        "${recipient[@]}" --to second@example.com --to third@example.com \
        --cc copy@example.com --cc copy2@example.com \
        --bcc blind@example.com --bcc blind2@example.com < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[2]}" = 'To:' ]
    [ "${lines[3]}" = '    recipient@example.com,' ]
    [ "${lines[4]}" = '    second@example.com,' ]
    [ "${lines[5]}" = '    third@example.com' ]
    [ "${lines[6]}" = 'Cc:' ]
    [ "${lines[7]}" = '    copy@example.com,' ]
    [ "${lines[8]}" = '    copy2@example.com' ]
    [ "${lines[9]}" = 'Bcc:' ]
    [ "${lines[10]}" = '    blind@example.com,' ]
    [ "${lines[11]}" = '    blind2@example.com' ]
}

@test "accepts an empty body with an explicit stdin argument" {
    run "$mime_email" "${sender[@]}" --cc copy@example.com - < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[2]}" = 'Cc:' ]
    [ "${lines[3]}" = '    copy@example.com' ]
    [ "${#lines[@]}" -eq 8 ]
}

@test "reads a hyphen-prefixed body filename after --" {
    printf '%s\n' 'Hyphen body' > ./-body.txt
    run "$mime_email" "${sender[@]}" --bcc blind@example.com -- -body.txt

    [ "$status" -eq 0 ]
    [ "${lines[2]}" = 'Bcc:' ]
    [ "${lines[3]}" = '    blind@example.com' ]
    [ "${lines[8]}" = 'Hyphen body' ]
}

@test "rejects an explicit empty body operand with or without --" {
    for syntax in direct after_separator; do
        args=('')
        if [[ "$syntax" == after_separator ]]; then
            args=(-- '')
        fi
        exit_status=0
        "$mime_email" "${sender[@]}" "${recipient[@]}" "${args[@]}" \
            < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *': body file path must not be empty.' ]]
    done
}

@test "preserves a body path consisting of whitespace" {
    printf 'Whitespace filename\n' > ' '
    run "$mime_email" "${sender[@]}" "${recipient[@]}" -- ' '

    [ "$status" -eq 0 ]
    [ "${lines[8]}" = 'Whitespace filename' ]
}

@test "writes a Base64 attachment between multipart boundaries" {
    printf 'hello\n' > 'example file.txt'
    run "$mime_email" "${sender[@]}" "${recipient[@]}" \
        --attach 'example file.txt' <<< "Message body"

    [ "$status" -eq 0 ]
    [[ "${lines[6]}" =~ ^Content-Type:\ multipart/mixed\;\ boundary=\"([^\"]+)\"$ ]]
    boundary="${BASH_REMATCH[1]}"
    [ "${lines[8]}" = "--$boundary" ]
    [ "${lines[11]}" = 'Message body' ]
    [ "${lines[12]}" = "--$boundary" ]
    [ "${lines[14]}" = '    name="example file.txt"' ]
    [ "${lines[15]}" = 'Content-Transfer-Encoding: base64' ]
    [ "${lines[16]}" = 'Content-Disposition: attachment;' ]
    [ "${lines[17]}" = '    filename="example file.txt"' ]
    [ "${lines[18]}" = 'aGVsbG8K' ]
    [ "${lines[19]}" = "--$boundary--" ]
}

@test "rejects a missing sender" {
    run "$mime_email" "${recipient[@]}" < /dev/null

    [ "$status" -eq 1 ]
    [[ "$output" == *'--from is mandatory.' ]]
}

@test "trims surrounding whitespace from sender and recipient values" {
    run "$mime_email" --from $' \tAlice alice@example.com\t ' \
        --to '  recipient@example.com  ' < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = '    Alice <alice@example.com>' ]
    [ "${lines[3]}" = '    recipient@example.com' ]
}

@test "rejects empty and whitespace-only addresses for every address option" {
    for option in --from --to --cc --bcc; do
        for address in '' $' \t '; do
            exit_status=0
            "$mime_email" "$option" "$address" "${sender[@]}" "${recipient[@]}" \
                < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

            [ "$exit_status" -eq 1 ]
            [ ! -s stdout.txt ]
            [[ "$(cat stderr.txt)" == *": $option requires a non-empty address." ]]
        done
    done
}

@test "rejects a missing recipient" {
    run "$mime_email" "${sender[@]}" < /dev/null

    [ "$status" -eq 1 ]
    [[ "$output" == *'at least one destination (to/cc/bcc) is required.' ]]
}

@test "reports an unknown option and usage on stderr" {
    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" --unknown \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    diagnostic="$(cat stderr.txt)"
    [[ "$diagnostic" == *'unknown option: --unknown'* ]]
    [[ "$diagnostic" == *'Usage: mime-email [OPTIONS] [<file>]'* ]]
}

@test "reports a duplicate body operand and usage on stderr" {
    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" first.txt second.txt \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    diagnostic="$(cat stderr.txt)"
    [[ "$diagnostic" == *'body file already specified: second.txt'* ]]
    [[ "$diagnostic" == *'Usage: mime-email [OPTIONS] [<file>]'* ]]
}

@test "reports failure when the multipart boundary timestamp cannot be generated" {
    mkdir mock-bin
    cat > mock-bin/date <<'EOF'
#!/bin/sh
if [ "$1" = +%s ]; then
    printf '%s\n' 'mock timestamp failure' >&2
    exit 42
fi
printf '%s\n' 'Mon, 22 Dec 2025 12:20:27 +0900'
EOF
    chmod +x mock-bin/date
    printf 'attachment\n' > attachment.txt
    exit_status=0
    PATH="$PWD/mock-bin:$PATH" "$mime_email" "${sender[@]}" "${recipient[@]}" \
        --attach attachment.txt < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -ne 0 ]
    [[ "$(cat stdout.txt)" == $'From:\n    sender@example.com'* ]]
    [[ "$(cat stdout.txt)" != *'Content-Type: multipart/mixed'* ]]
    [[ "$(cat stderr.txt)" == *'mock timestamp failure'* ]]
}

@test "reports a missing value for every option that requires one" {
    for option in --from --to --cc --bcc --subject --date --attach; do
        exit_status=0
        "$mime_email" "${sender[@]}" "${recipient[@]}" "$option" \
            < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *": $option requires a value." ]]
    done
}

@test "consumes an option-like token as a value" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --subject --to < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[4]}" = 'Subject:' ]
    [ "${lines[5]}" = '    =?UTF-8?B?LS10bw==?=' ]
}

@test "folds encoded recipient names and puts commas on address lines" {
    run "$mime_email" "${sender[@]}" --to 'First Name first@example.com' \
        --to 'Second Name second@example.com' < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[2]}" = 'To:' ]
    [ "${lines[3]}" = '    =?UTF-8?B?Rmlyc3QgTmFtZQ==?=' ]
    [ "${lines[4]}" = '    <first@example.com>,' ]
    [ "${lines[5]}" = '    =?UTF-8?B?U2Vjb25kIE5hbWU=?=' ]
    [ "${lines[6]}" = '    <second@example.com>' ]
}

@test "round-trips UTF-8 including a noncharacter at a split boundary" {
    prefix='12345678901234567890123456789012345678901234'
    for character in 'あ' '😀' $'\xef\xbf\xbf'; do
        case "$character" in
            'あ') expected_word='    =?UTF-8?B?44GC?=' ;;
            '😀') expected_word='    =?UTF-8?B?8J+YgA==?=' ;;
            $'\xef\xbf\xbf') expected_word='    =?UTF-8?B?77+/?=' ;;
        esac
        subject="$prefix$character"
        run "$mime_email" "${sender[@]}" "${recipient[@]}" --subject "$subject" < /dev/null

        [ "$status" -eq 0 ]
        [ "${lines[4]}" = 'Subject:' ]
        [ "${lines[5]}" = '    =?UTF-8?B?MTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDEyMzQ=?=' ]
        [ "${lines[6]}" = "$expected_word" ]
        [ "${#lines[5]}" -eq 76 ]
        decoded="$(
            for word in "${lines[5]}" "${lines[6]}"; do
                payload="${word#*B?}"
                printf '%s' "${payload%\?=}" | base64 -d
            done
        )"
        [ "$decoded" = "$subject" ]
    done
}

@test "rejects malformed UTF-8 before producing a message" {
    for invalid in $'\xc0\x80' $'\xed\xa0\x80' $'bad\xf4\x90\x80\x80text' $'\xe3\x81'; do
        for option in --subject --from --to --cc --bcc; do
            value="$invalid"
            if [[ "$option" != --subject ]]; then
                value+=" test@example.com"
            fi
            exit_status=0
            "$mime_email" "${sender[@]}" "${recipient[@]}" "$option" "$value" \
                < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

            [ "$exit_status" -eq 1 ]
            [ ! -s stdout.txt ]
            [[ "$(cat stderr.txt)" == *": cannot encode $option as UTF-8." ]]
        done
    done
}

@test "writes an empty Subject header when explicitly requested" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --subject '' \
        --date "$mail_date" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[4]}" = 'Subject:' ]
    [ "${lines[5]}" = "Date: $mail_date" ]
}

@test "rejects explicit empty date and attachment values" {
    for option in --date --attach; do
        exit_status=0
        "$mime_email" "${sender[@]}" "${recipient[@]}" "$option" '' \
            < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *": $option requires a non-empty value." ]]
    done
}

@test "uses the last valid value for each single-value option" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --from last@example.com \
        --subject Hello --subject '' --date 'first date' --date "$mail_date" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = '    last@example.com' ]
    [ "${lines[4]}" = 'Subject:' ]
    [ "${lines[5]}" = "Date: $mail_date" ]
}

@test "rejects an invalid single-value option before a later valid occurrence" {
    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" --date '' --date "$mail_date" \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    [[ "$(cat stderr.txt)" == *': --date requires a non-empty value.' ]]
}

@test "rejects a missing body file" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" missing.txt

    [ "$status" -eq 1 ]
    [[ "$output" == *"body file not found: 'missing.txt'" ]]
}

@test "rejects a missing attachment" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach missing.txt < /dev/null

    [ "$status" -eq 1 ]
    [[ "$output" == *'attachment file not found: missing.txt' ]]
}

@test "rejects CR and LF in header option values before writing output" {
    for option in --from --to --cc --bcc --subject --date; do
        for value in $'hoge\n' $'ho\rge'; do
            exit_status=0
            "$mime_email" "${sender[@]}" "${recipient[@]}" "$option" "$value" \
                < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

            [ "$exit_status" -eq 1 ]
            [ ! -s stdout.txt ]
            [[ "$(cat stderr.txt)" == *": $option value contains CR or LF." ]]
        done
    done
}

@test "accepts a value whose trailing newline was removed by command substitution" {
    addr="$(printf 'hoge\n')"
    run "$mime_email" "${sender[@]}" --to "$addr" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[3]}" = '    hoge' ]
}

@test "counts indentation and the trailing comma toward the address line limit" {
    printf -v last_address '%0994d' 0
    first_address="${last_address:1}"
    run "$mime_email" --from "$last_address" --to "$first_address" --to "$last_address" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = "    $last_address" ]
    [ "${lines[3]}" = "    $first_address," ]
    [ "${lines[4]}" = "    $last_address" ]
    [ "${#lines[1]}" -eq 998 ]
    [ "${#lines[3]}" -eq 998 ]
    [ "${#lines[4]}" -eq 998 ]

    exit_status=0
    "$mime_email" "${sender[@]}" --to "$last_address" "${recipient[@]}" \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    [[ "$(cat stderr.txt)" == *': --to header line exceeds 998 bytes.' ]]
}

@test "rejects a 999-byte address line for each address option" {
    printf -v prefix '%0992d' 0
    address="${prefix}あ"
    for option in --from --to --cc --bcc; do
        exit_status=0
        "$mime_email" "${sender[@]}" "${recipient[@]}" "$option" "$address" \
            < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *": $option header line exceeds 998 bytes." ]]
    done
}

@test "copies an oversized body line unchanged" {
    printf -v body '%01000d' 0
    run "$mime_email" "${sender[@]}" "${recipient[@]}" <<< "$body"

    [ "$status" -eq 0 ]
    [ "${lines[8]}" = "$body" ]
}

@test "counts the Subject prefix toward its inline limit and applies the display name limit separately" {
    printf -v short_name '%0256d' 0
    printf -v short_subject '%0247d' 0
    long_name="${short_name}1"
    long_subject="${short_subject}1"
    run "$mime_email" --from "$short_name sender@example.com" "${recipient[@]}" \
        --subject "$short_subject" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = "    $short_name <sender@example.com>" ]
    [ "${lines[4]}" = "Subject: $short_subject" ]
    [ "${#lines[4]}" -eq 256 ]

    run "$mime_email" --from "$long_name sender@example.com" "${recipient[@]}" \
        --subject "$long_subject" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[0]}" = 'From:' ]
    [ "${lines[7]}" = '    <sender@example.com>' ]
    [ "${lines[10]}" = 'Subject:' ]
    decoded_name="$(
        for word in "${lines[@]:1:6}"; do
            payload="${word#*B?}"
            printf '%s' "${payload%\?=}" | base64 -d
        done
    )"
    decoded_subject="$(
        for word in "${lines[@]:11:6}"; do
            payload="${word#*B?}"
            printf '%s' "${payload%\?=}" | base64 -d
        done
    )"
    [ "$decoded_name" = "$long_name" ]
    [ "$decoded_subject" = "$long_subject" ]
}

@test "counts the header prefix and UTF-8 bytes toward the Date line limit" {
    printf -v prefix '%0989d' 0
    date_value="${prefix}あ"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --date "$date_value" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[4]}" = "Date: $date_value" ]

    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" --date "${date_value}x" \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    [[ "$(cat stderr.txt)" == *': --date header line exceeds 998 bytes.' ]]
}

@test "rejects CR and LF in attachment basenames before writing output" {
    for filename in $'report.txt\n' $'report\r.txt'; do
        printf 'attachment\n' > "$filename"
        exit_status=0
        "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" \
            < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

        [ "$exit_status" -eq 1 ]
        [ ! -s stdout.txt ]
        [[ "$(cat stderr.txt)" == *': --attach filename contains CR or LF.' ]]
    done
}

@test "accepts line breaks in attachment parent directories" {
    directory=$'reports\r\narchive'
    mkdir -- "$directory"
    printf 'hello\n' > "$directory/report.txt"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" \
        --attach "$directory/report.txt" < /dev/null

    [ "$status" -eq 0 ]
    [[ "$output" == *'filename="report.txt"'* ]]
    [[ "$output" == *'aGVsbG8K'* ]]
}

@test "escapes quotes and backslashes in both attachment parameters" {
    filename='a"b\c.txt'
    printf 'attachment\n' > "$filename"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[13]}" = '    name="a\"b\\c.txt"' ]
    [ "${lines[16]}" = '    filename="a\"b\\c.txt"' ]
}

@test "percent-encodes UTF-8 attachment parameters" {
    filename='資料 1%.txt'
    printf 'attachment\n' > "$filename"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[13]}" = "    name*=UTF-8''%E8%B3%87%E6%96%99%201%25.txt" ]
    [ "${lines[16]}" = "    filename*=UTF-8''%E8%B3%87%E6%96%99%201%25.txt" ]
}

@test "splits long attachment parameters without splitting a percent escape" {
    prefix='123456789012345678901234567890123456789012345'
    filename="${prefix}資料.txt"
    printf 'attachment\n' > "$filename"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[13]}" = "    name*0*=UTF-8''$prefix%E8;" ]
    [ "${lines[14]}" = '    name*1*=%B3%87%E6%96%99.txt' ]
    [ "${lines[17]}" = "    filename*0*=UTF-8''$prefix%E8;" ]
    [ "${lines[18]}" = '    filename*1*=%B3%87%E6%96%99.txt' ]
}

@test "rejects ASCII controls in attachment basenames before writing output" {
    filename=$'report\t.txt'
    printf 'attachment\n' > "$filename"
    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    [[ "$(cat stderr.txt)" == *': --attach filename contains an ASCII control character or is not valid UTF-8.' ]]
}

@test "rejects malformed UTF-8 in an attachment basename before checking the file" {
    exit_status=0
    "$mime_email" "${sender[@]}" "${recipient[@]}" --attach $'report\xf4\x90\x80\x80.txt' \
        < /dev/null > stdout.txt 2> stderr.txt || exit_status=$?

    [ "$exit_status" -eq 1 ]
    [ ! -s stdout.txt ]
    [[ "$(cat stderr.txt)" == *': --attach filename contains an ASCII control character or is not valid UTF-8.' ]]
}
