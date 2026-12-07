# `bin/mime-email`

Construct a MIME email message from command-line options and an optional body file.

## Description

See [the CLI contract](contract.md) for options and message formatting.

## Stdin

Body text when the body operand is omitted or is `-`.

## Stdout

The MIME message or the requested version line.

## Stderr

Validation and runtime diagnostics, including usage text for argument errors that invoke usage.

## Exit

- `0`: The message or version line was written successfully.
- `1`: An argument or input file failed validation.

## Function Summary

| Function | Summary |
| --- | --- |
| [`usage`](#shdox-function-1) | Print command usage and exit. |
| [`valid_utf8`](#shdox-function-2) | Check that a value survives conversion through UTF-16BE byte for byte. |
| [`encode_str`](#shdox-function-3) | Format a display name or subject for a mail header. |
| [`encode_addr`](#shdox-function-4) | Format an address with an optional display name. |
| [`cat_body_file`](#shdox-function-5) | Copy the message body from the selected input. |
| [`validate_attachment_name`](#shdox-function-6) | Validate the basename that will be written into attachment headers. |
| [`get_mime_type`](#shdox-function-7) | Determine the MIME type of an attachment. |
| [`print_attachment_parameter`](#shdox-function-8) | Write a MIME parameter for a validated attachment basename. |
| [`generate_boundary`](#shdox-function-9) | Generate a delimiter value for the multipart message. |
| [`format_address_header`](#shdox-function-10) | Format an address header and check the byte length of each continuation line. |

## Function Details

<a id="shdox-function-1"></a>

### `usage`

Print command usage and exit.

#### Stderr

Usage text for the command.

#### Exit

- `1`: Argument parsing failed.

<a id="shdox-function-2"></a>

### `valid_utf8`

Check that a value survives conversion through UTF-16BE byte for byte.

#### Param

- `$1`: The UTF-8 value to validate.

#### Return

- `1`: Conversion failed or changed the value.

<a id="shdox-function-3"></a>

### `encode_str`

Format a display name or subject for a mail header.

#### Param

- `$1`: The text to format.
- `$2`: The option name for diagnostics.
- `$3`: The maximum byte length for unencoded text.

#### Stdout

ASCII alphanumeric text within the byte limit, or UTF-8 Base64 encoded words on continuation lines.

#### Return

- `1`: The input is malformed UTF-8 or the encoder failed.

<a id="shdox-function-4"></a>

### `encode_addr`

Format an address with an optional display name.

#### Description

Trim surrounding whitespace before splitting the display name from the final token.

#### Param

- `$1`: A bare address or a display name followed by an address.
- `$2`: The option name for diagnostics.

#### Stdout

The formatted address.

#### Stderr

A diagnostic naming the option if validation or encoding fails.

#### Return

- `1`: The value is empty after trimming or the display name could not be encoded.

<a id="shdox-function-5"></a>

### `cat_body_file`

Copy the message body from the selected input.

#### Param

- `$1`: The body path, or an empty string or `-` to read standard input.

#### Stdin

The body when no body file is selected.

#### Stdout

The original body bytes.

#### Exit

- `1`: The body path is not a regular file.

<a id="shdox-function-6"></a>

### `validate_attachment_name`

Validate the basename that will be written into attachment headers.

#### Param

- `$1`: The attachment basename.

#### Return

- `1`: The basename contains an ASCII control character or is malformed UTF-8.

<a id="shdox-function-7"></a>

### `get_mime_type`

Determine the MIME type of an attachment.

#### Param

- `$1`: The attachment path.

#### Stdout

The MIME type reported by file, or application/octet-stream when file is unavailable.

<a id="shdox-function-8"></a>

### `print_attachment_parameter`

Write a MIME parameter for a validated attachment basename.

#### Param

- `$1`: The parameter name.
- `$2`: The attachment basename.

#### Stdout

The parameter on one or more continuation lines.

<a id="shdox-function-9"></a>

### `generate_boundary`

Generate a delimiter value for the multipart message.

#### Stdout

A boundary derived from the Unix timestamp, process ID, and Bash random value.

#### Return

- `other`: The timestamp command failed.

<a id="shdox-function-10"></a>

### `format_address_header`

Format an address header and check the byte length of each continuation line.

#### Param

- `$1`: The header name.
- `$2`: The option name for diagnostics.
- `$3`: The first formatted address, followed by any additional formatted addresses as separate arguments.

#### Stdout

The header with every address on a continuation line.

#### Stderr

A diagnostic naming the option if a line exceeds 998 bytes.

#### Return

- `1`: A continuation line exceeds 998 bytes.
