package sa.natbokh.api.user;

import java.util.Optional;
import java.util.regex.Pattern;

/**
 * Mobile numbers in one form (E.164), so "01001234567", "+20 100 123 4567" and
 * "٠١٠٠١٢٣٤٥٦٧" are the same user.
 *
 * Local Egyptian (01x…, 11 digits) and Saudi (05…, 10 digits) numbers get their
 * country code; anything else must start with + or 00.
 */
public final class PhoneNumbers {

    private static final Pattern EGYPT_LOCAL = Pattern.compile("01[0125]\\d{8}");
    private static final Pattern EGYPT_INTL = Pattern.compile("201[0125]\\d{8}");
    private static final Pattern SAUDI_LOCAL = Pattern.compile("05\\d{8}");
    private static final Pattern SAUDI_INTL = Pattern.compile("9665\\d{8}");
    private static final Pattern E164_DIGITS = Pattern.compile("[1-9]\\d{7,14}");

    private PhoneNumbers() {
    }

    public static Optional<String> normalize(String raw) {
        if (raw == null) {
            return Optional.empty();
        }
        StringBuilder digits = new StringBuilder();
        boolean plus = false;
        for (char c : raw.trim().toCharArray()) {
            if (c == '+' && digits.isEmpty()) {
                plus = true;
            } else if (c >= '0' && c <= '9') {
                digits.append(c);
            } else if (c >= '٠' && c <= '٩') {          // Arabic-Indic
                digits.append((char) ('0' + (c - '٠')));
            } else if (c >= '۰' && c <= '۹') {          // Persian
                digits.append((char) ('0' + (c - '۰')));
            } else if (c != ' ' && c != '-' && c != '(' && c != ')' && c != '.') {
                return Optional.empty();
            }
        }
        String d = digits.toString();
        if (!plus && d.startsWith("00")) {
            plus = true;
            d = d.substring(2);
        }
        if (!plus) {
            if (EGYPT_LOCAL.matcher(d).matches()) {
                return Optional.of("+20" + d.substring(1));
            }
            if (SAUDI_LOCAL.matcher(d).matches()) {
                return Optional.of("+966" + d.substring(1));
            }
            if (EGYPT_INTL.matcher(d).matches() || SAUDI_INTL.matcher(d).matches()) {
                return Optional.of("+" + d);
            }
            return Optional.empty();
        }
        // +20 0100… (extra trunk zero) is common: drop it.
        if (d.startsWith("200") && EGYPT_INTL.matcher("20" + d.substring(3)).matches()) {
            d = "20" + d.substring(3);
        }
        if (d.startsWith("9660") && SAUDI_INTL.matcher("966" + d.substring(4)).matches()) {
            d = "966" + d.substring(4);
        }
        return E164_DIGITS.matcher(d).matches() ? Optional.of("+" + d) : Optional.empty();
    }
}
