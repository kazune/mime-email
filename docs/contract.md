# mime-email CLI contract

```text
mime-email [OPTION]... [FILE]
```

`mime-email` constructs one MIME message and writes it to standard output for use by another program or redirection to a file.

## Arguments and validation

| Argument | Behavior |
| --- | --- |
| `--from ADDR` | Sets the `From` header and is required. |
| `--to ADDR`, `--cc ADDR`, `--bcc ADDR` | Add recipients to the corresponding header in argument order. At least one recipient option is required, and each option may be repeated. |
| `--subject TEXT` | Sets the subject. An empty subject omits the `Subject` header. |
| `--date STRING` | Supplies the `Date` header value verbatim. The default comes from `date -R`. |
| `--attach FILE` | Adds an attachment. This option may be repeated, and attachments appear in argument order. |
| `FILE` | Supplies the body from a file. An omitted operand or the operand `-` reads the body from standard input. |

Each option takes its value as a separate argument.
The command accepts at most one body operand.
A final `--` ends option parsing, and a single operand after it can specify a body path beginning with a hyphen.
Two or more operands after `--`, or a body operand after `--` when a body operand was already supplied, cause an error.
The command checks that any named body file and each attachment are regular files before writing message headers.

An address argument may contain a bare address or a display name followed by the address.
When the argument ends with a non-whitespace token preceded by whitespace, the final token is the address and surrounding whitespace is trimmed from the preceding display name.
A nonempty display name is rendered before the address in the form `name <address>`.
The command treats address and date values as text and performs no syntax validation for either.

## Message output

Headers appear in the order `From`, `To`, `Cc`, `Bcc`, `Subject`, `Date`, and `MIME-Version`, with recipient headers included for the corresponding supplied options.
For each recipient header, the first address follows the header name and each subsequent address is preceded by a comma, an LF, and four ASCII spaces.
The last address has no trailing comma.
`MIME-Version` is set to `1.0`.
Display names and subjects consisting entirely of ASCII letters and digits are emitted as supplied.
Other display names and subjects are emitted as Base64 MIME encoded words labeled `UTF-8`.
Generated lines use LF, and body bytes retain their input line endings.
An empty body is accepted.

With zero attachments, the message contains one `text/plain` body with charset `utf-8` and transfer encoding `8bit`.
With attachments, the message is `multipart/mixed`, and the same plain text body is the first part.
The generated boundary delimits the body and attachment parts and appears in the closing delimiter.
Consumers should read the boundary value from the top-level `Content-Type` header.

Each attachment uses the basename of its path for the `name` and `filename` parameters and has disposition `attachment`.
The attachment MIME type comes from `file --mime-type`, with `application/octet-stream` used when the `file` command is unavailable.
Attachment content is Base64-encoded and folded at 76 characters per line.

## Exit status and diagnostics

Successful generation exits with status `0`.
A missing sender, missing recipient options, an invalid body operand count, an unknown option, or a missing or non-regular input file exits with status `1`.
Missing required arguments, invalid operands after `--`, and file validation errors have diagnostics on standard error.
Unknown options and duplicate body operands encountered during ordinary argument parsing print usage to standard output.
An I/O or utility failure during message generation can leave partial output on standard output.

## Runtime

The command runs under Bash and uses the system utilities `basename`, `base64`, `cat`, `date`, `fold`, `sed`, and `tr`.
The optional `file` utility supplies attachment MIME types.

## Needs confirmation

- **Empty and whitespace-sensitive arguments.** An empty recipient value currently counts toward the required recipient options, and trailing whitespace can prevent display-name parsing.
- **Missing option values.** The parser reads the next token as the value, including a token that looks like an option, and Bash reports an unset positional parameter if there is no next token.
- **Repeated single-value options.** The implementation uses the last value for `--from`, `--subject`, and `--date`.
- **Header text and filenames.** The supported handling of embedded line breaks, long encoded words, and filenames containing quotes or non-ASCII characters requires confirmation.
- **Runtime compatibility.** The minimum supported Bash version, supported operating systems, and supported utility implementations require confirmation.
- **Diagnostic stability.** The stable exit codes for runtime failures and the extent to which callers may rely on diagnostic text and output streams require confirmation.
