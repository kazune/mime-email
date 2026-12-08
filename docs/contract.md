# mime-email CLI contract (0.3.0-dev)

```text
mime-email [OPTION]... [FILE]
mime-email --help
mime-email --version
```

`mime-email` constructs one MIME message and writes it to standard output for use by another program or redirection to a file.

## Help

Run `mime-email --help` by itself to print usage to standard output.
The command exits with status `0` without reading standard input or writing a diagnostic.
With other arguments, the command uses ordinary message argument parsing and reports `--help` as an unknown option if it encounters it in option position.

## Version

Run `mime-email --version` by itself to print the command version.
It writes one line to standard output containing the literal `mime-email`, one ASCII space, and the version number, followed by LF.
The version number has the form `MAJOR.MINOR.PATCH` for a release and `MAJOR.MINOR.PATCH-dev` during development.
The command exits with status `0` without reading standard input or writing a diagnostic.
With other arguments, the command uses ordinary message argument parsing and reports `--version` as an unknown option if it encounters it in option position.

## Arguments and validation

| Argument | Behavior |
| --- | --- |
| `--from ADDR` | Sets the `From` header and is required. |
| `--to ADDR`, `--cc ADDR`, `--bcc ADDR` | Add recipients to the corresponding header in argument order. At least one recipient option is required, and each option may be repeated. |
| `--subject TEXT` | Writes a `Subject` header, including an empty `Subject:` line when the value is empty. |
| `--date STRING` | Supplies the `Date` header value verbatim. The default comes from `date -R`. |
| `--attach FILE` | Adds an attachment. This option may be repeated, and attachments appear in argument order. |
| `FILE` | Supplies the body from a file. An omitted operand or the operand `-` reads the body from standard input. |

Each message generation option takes its value as a separate argument.
The next argument is consumed as the value, even if it starts with a hyphen or is an explicit empty string.
If there is no next argument, the command reports the option name on standard error, writes nothing to standard output, and exits with status `1`.

`--date` and `--attach` reject an explicit empty string with the same exit status and output streams, and the diagnostic identifies the option whose value is empty.
`--date` and `--attach` use nonempty values as supplied, including any whitespace.

If `--from`, `--subject`, or `--date` is specified more than once, the last value sets the corresponding header.
Each occurrence is validated in argument order, and a later valid value cannot override an earlier validation error.

`--from`, `--to`, `--cc`, `--bcc`, `--subject`, and `--date` reject CR and LF anywhere in the argument, including before address whitespace is trimmed.
This validation reports the option name on standard error, leaves standard output empty, and exits with status `1`.

The command accepts at most one body operand.
An explicit empty body operand, including after `--`, causes a diagnostic on standard error and exit status `1` with no output on standard output.
Whitespace in a nonempty body path is preserved.
A final `--` ends option parsing, and a single operand after it can specify a body path beginning with a hyphen.
Two or more operands after `--`, or a body operand after `--` when a body operand was already supplied, cause an error.
The command checks that any named body file and each attachment are regular files before writing message headers.

Pass a bare address or a display name and address together as one argument, for example `--to 'Display Name user@example.com'`.
The command trims leading and trailing whitespace from every address argument before parsing it.
An empty result exits with status `1`, reports the option name on standard error, and leaves standard output empty.

When the trimmed value contains whitespace, the final token is the address and surrounding whitespace is trimmed from the preceding display name.
A nonempty display name is rendered before the address in the form `name <address>`.
The command treats address and date values as text and performs no syntax validation for either.

## Message output

Headers appear in the order `From`, `To`, `Cc`, `Bcc`, `Subject`, `Date`, and `MIME-Version`, with recipient headers included for the corresponding supplied options.
The `Subject` header is omitted when `--subject` is absent.

The `From`, `To`, `Cc`, and `Bcc` header names each occupy their own line, and the value starts on a continuation line indented by four ASCII spaces.
Each additional recipient follows a comma, an LF, and four ASCII spaces, and the last address has no trailing comma.
Each generated address header line is limited to 998 bytes excluding the line ending, including the indentation and any display name, angle brackets, or trailing comma on that line.
A longer address header line causes the command to identify the option on standard error, leave standard output empty, and exit with status `1`.

`MIME-Version` is set to `1.0`.
An ASCII alphanumeric display name is emitted as supplied if it is at most 256 bytes long.
An ASCII alphanumeric subject is emitted as supplied if the entire line is at most 256 bytes, including the nine-byte `Subject: ` prefix and excluding the line ending.
Longer values and values containing other characters are emitted as UTF-8 Base64 MIME encoded words.

The `Date` header is limited to 998 bytes including the `Date: ` prefix and excluding the line ending.
A longer date header causes the command to report `--date` on standard error, leave standard output empty, and exit with status `1`.

Each encoded word independently represents at most 45 bytes of well-formed UTF-8 and contains only complete Unicode scalar values, including noncharacters.
Each encoded word occupies its own continuation line beginning with four ASCII spaces, for at most 76 characters including indentation.
For an encoded display name, the associated angle-bracketed address appears on its own continuation line after the last encoded word.
Malformed UTF-8 in text that requires encoding exits with status `1`, names the option on standard error, and leaves standard output empty.

Generated lines use LF, and body bytes retain their input line endings.
For SMTP transport, each input body line must be at most 998 bytes excluding its line ending.
The command copies the body without checking the line length or inserting line breaks within it.
An empty body is accepted.

With zero attachments, the message contains one `text/plain` body with charset `utf-8` and transfer encoding `8bit`.
With attachments, the message is `multipart/mixed`, and the same plain text body is the first part.
The generated boundary delimits the body and attachment parts and appears in the closing delimiter.
Consumers should read the boundary value from the top-level `Content-Type` header.

Each attachment uses the basename of its path for the `name` and `filename` parameters and has disposition `attachment`.
If that basename contains an ASCII control character or is malformed UTF-8, the command reports `--attach` on standard error, leaves standard output empty, and exits with status `1`.
Filename validation applies only to the basename, so directories in the attachment path may contain CR or LF.
The basename is validated before the attachment is checked for existence.

Both parameters start on continuation lines indented by four ASCII spaces.
A printable ASCII basename whose escaped value is at most 56 characters is quoted, with double quotes and backslashes escaped by a backslash.
Other basenames use RFC 2231 extended parameters with a UTF-8 charset and an empty language.
In extended values, ASCII letters, digits, periods, underscores, and hyphens appear literally, and all other bytes are percent-encoded with uppercase hexadecimal digits.
Extended values longer than 48 characters are split into numbered segments without splitting a percent escape.

The attachment MIME type comes from `file --mime-type`, with `application/octet-stream` used when the `file` command is unavailable.
Attachment content is Base64-encoded and folded at 76 characters per line.

## Exit status and diagnostics

Successful generation exits with status `0`.
Argument and input validation errors exit with status `1` and leave standard output empty.
The command writes diagnostics to standard error and identifies the relevant option or file when applicable.
Unknown options and duplicate body operands encountered during ordinary argument parsing also print usage to standard error.
Diagnostic wording and source line numbers may vary.

An I/O or utility failure during message generation exits with a nonzero status and may leave partial output on standard output.

## Installation

From the repository root, run `make check-deps` to check the runtime tools and `make install` to install the CLI.
Installation uses the system `install` utility and places the executable in `/usr/local/bin/mime-email` by default.

To install in your home directory, set `PREFIX` and make sure the resulting `bin` directory is on `PATH`.

```sh
make install PREFIX="$HOME/.local"
mime-email --version
```

Set `DESTDIR` to a staging directory to prepend it to the installation path.

## Runtime

The command runs under Bash and uses the system utilities `basename`, `base64`, `cat`, `date`, `fold`, and `tr`.
`iconv` with conversion support between UTF-8 and UTF-16BE validates encoded subjects and display names and non-ASCII attachment basenames.
The optional `file` utility supplies attachment MIME types.
Run `make check-deps` from the repository root to check that the runtime tools are on `PATH`.
The check reports missing tools on standard error and fails if a required tool is missing.

## Sending with msmtp

```sh
echo "hello mime-email" \
    | mime-email \
         --from "me@example.com" \
         --to "John Smith a@example.com" \
         --to "b@example.com" \
         --subject "test mail" \
         --attach README.md \
    | msmtp -v -t
```

If your SMTP gateway requires CRLF line endings, convert the message in the pipeline before passing it to `msmtp`.

```sh
mime-email ... | sed 's/\r*$/\r/' | msmtp -t
```

### Configuring msmtp on RHEL or Rocky Linux 9

```sh
sudo dnf install epel-release
sudo dnf install msmtp
touch ~/.msmtprc
chmod 600 ~/.msmtprc
```

Configure `~/.msmtprc` with your SMTP account settings.

```msmtprc
account default
host mail.example.com
port 465
auth on
from me@example.com
user me
password YOUR_SMTP_PASSWORD
tls on
tls_starttls off
tls_trust_file /etc/ssl/certs/ca-bundle.crt
```
