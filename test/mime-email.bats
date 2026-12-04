setup() {
    mime_email="$BATS_TEST_DIRNAME/../bin/mime-email"
    mail_date='Mon, 22 Dec 2025 12:20:27 +0900'
    sender=(--from sender@example.com)
    recipient=(--to recipient@example.com)
    cd "$BATS_TEST_TMPDIR"
}

@test "writes a plain MIME message from stdin" {
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --date "$mail_date" <<< "Hello"

    [ "$status" -eq 0 ]
    [ "$output" = "From: sender@example.com
To: recipient@example.com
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
    [ "${lines[3]}" = 'To: recipient@example.com,' ]
    [ "${lines[4]}" = '    second@example.com' ]
    [ "${lines[5]}" = 'Cc: copy@example.com' ]
    [ "${lines[6]}" = 'Bcc: blind@example.com' ]
    [ "${lines[7]}" = 'Subject:' ]
    [ "${lines[8]}" = '    =?UTF-8?B?SGVsbG8gd29ybGQ=?=' ]
    [ "${lines[13]}" = 'File body' ]
}

@test "folds each recipient header between addresses in argument order" {
    run "$mime_email" "${sender[@]}" \
        "${recipient[@]}" --to second@example.com --to third@example.com \
        --cc copy@example.com --cc copy2@example.com \
        --bcc blind@example.com --bcc blind2@example.com < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = 'To: recipient@example.com,' ]
    [ "${lines[2]}" = '    second@example.com,' ]
    [ "${lines[3]}" = '    third@example.com' ]
    [ "${lines[4]}" = 'Cc: copy@example.com,' ]
    [ "${lines[5]}" = '    copy2@example.com' ]
    [ "${lines[6]}" = 'Bcc: blind@example.com,' ]
    [ "${lines[7]}" = '    blind2@example.com' ]
}

@test "accepts an empty body with an explicit stdin argument" {
    run "$mime_email" "${sender[@]}" --cc copy@example.com - < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = 'Cc: copy@example.com' ]
    [ "${#lines[@]}" -eq 6 ]
}

@test "reads a hyphen-prefixed body filename after --" {
    printf '%s\n' 'Hyphen body' > ./-body.txt
    run "$mime_email" "${sender[@]}" --bcc blind@example.com -- -body.txt

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = 'Bcc: blind@example.com' ]
    [ "${lines[6]}" = 'Hyphen body' ]
}

@test "writes a Base64 attachment between multipart boundaries" {
    printf 'hello\n' > 'example file.txt'
    run "$mime_email" "${sender[@]}" "${recipient[@]}" \
        --attach 'example file.txt' <<< "Message body"

    [ "$status" -eq 0 ]
    [[ "${lines[4]}" =~ ^Content-Type:\ multipart/mixed\;\ boundary=\"([^\"]+)\"$ ]]
    boundary="${BASH_REMATCH[1]}"
    [ "${lines[6]}" = "--$boundary" ]
    [ "${lines[9]}" = 'Message body' ]
    [ "${lines[10]}" = "--$boundary" ]
    [ "${lines[12]}" = '    name="example file.txt"' ]
    [ "${lines[13]}" = 'Content-Transfer-Encoding: base64' ]
    [ "${lines[14]}" = 'Content-Disposition: attachment;' ]
    [ "${lines[15]}" = '    filename="example file.txt"' ]
    [ "${lines[16]}" = 'aGVsbG8K' ]
    [ "${lines[17]}" = "--$boundary--" ]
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
    [ "${lines[0]}" = 'From: Alice <alice@example.com>' ]
    [ "${lines[1]}" = 'To: recipient@example.com' ]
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
    [[ "$(cat stdout.txt)" == 'From: sender@example.com'* ]]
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
    [ "${lines[2]}" = 'Subject:' ]
    [ "${lines[3]}" = '    =?UTF-8?B?LS10bw==?=' ]
}

@test "folds encoded recipient names and puts commas on address lines" {
    run "$mime_email" "${sender[@]}" --to 'First Name first@example.com' \
        --to 'Second Name second@example.com' < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[1]}" = 'To:' ]
    [ "${lines[2]}" = '    =?UTF-8?B?Rmlyc3QgTmFtZQ==?=' ]
    [ "${lines[3]}" = '    <first@example.com>,' ]
    [ "${lines[4]}" = '    =?UTF-8?B?U2Vjb25kIE5hbWU=?=' ]
    [ "${lines[5]}" = '    <second@example.com>' ]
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
        [ "${lines[2]}" = 'Subject:' ]
        [ "${lines[3]}" = '    =?UTF-8?B?MTIzNDU2Nzg5MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDEyMzQ=?=' ]
        [ "${lines[4]}" = "$expected_word" ]
        [ "${#lines[3]}" -eq 76 ]
        decoded="$(
            for word in "${lines[3]}" "${lines[4]}"; do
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
    [ "${lines[2]}" = 'Subject:' ]
    [ "${lines[3]}" = "Date: $mail_date" ]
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
    [ "${lines[0]}" = 'From: last@example.com' ]
    [ "${lines[2]}" = 'Subject:' ]
    [ "${lines[3]}" = "Date: $mail_date" ]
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
    [ "${lines[1]}" = 'To: hoge' ]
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
    [ "${lines[11]}" = '    name="a\"b\\c.txt"' ]
    [ "${lines[14]}" = '    filename="a\"b\\c.txt"' ]
}

@test "percent-encodes UTF-8 attachment parameters" {
    filename='資料 1%.txt'
    printf 'attachment\n' > "$filename"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[11]}" = "    name*=UTF-8''%E8%B3%87%E6%96%99%201%25.txt" ]
    [ "${lines[14]}" = "    filename*=UTF-8''%E8%B3%87%E6%96%99%201%25.txt" ]
}

@test "splits long attachment parameters without splitting a percent escape" {
    prefix='123456789012345678901234567890123456789012345'
    filename="${prefix}資料.txt"
    printf 'attachment\n' > "$filename"
    run "$mime_email" "${sender[@]}" "${recipient[@]}" --attach "$filename" < /dev/null

    [ "$status" -eq 0 ]
    [ "${lines[11]}" = "    name*0*=UTF-8''$prefix%E8;" ]
    [ "${lines[12]}" = '    name*1*=%B3%87%E6%96%99.txt' ]
    [ "${lines[15]}" = "    filename*0*=UTF-8''$prefix%E8;" ]
    [ "${lines[16]}" = '    filename*1*=%B3%87%E6%96%99.txt' ]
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
