// What a password must be, said once, for every place that sets one (a staff account, a staff member choosing their own, a citizen
// registering or resetting).
//   - 8 to 72 characters: bcrypt only reads the first 72 bytes, so a longer one would not actually be used in full, and an enormous
//     one is a cheap way to make the server work
//   - at least one letter and one digit
//   - not one of the passwords everybody tries first
const COMMON = new Set([
    'password', 'password1', 'password12', 'password123', 'passw0rd', 'p@ssw0rd', 'p@ssword', 'p@ssword1', 'qwerty123', 'qwertyuiop',
    '12345678', '123456789', '1234567890', '11111111', '00000000', 'abc12345', 'abcd1234', 'iloveyou', 'iloveyou1', 'welcome1',
    'welcome123', 'admin123', 'administrator', 'letmein1', 'sanfernando', 'sanfernando1', 'sanfernando123', 'eps12345', 'eps123456',
]);

// returns '' when the password is acceptable, otherwise a sentence that says what is missing
exports.passwordProblem = (password) => {
    const p = String(password == null ? '' : password);
    if (p.length < 8) return 'The password must be at least 8 characters.';
    if (Buffer.byteLength(p) > 72) return 'The password must be 72 characters or fewer.';
    if (!/[A-Za-z]/.test(p) || !/\d/.test(p)) return 'The password must have at least one letter and one number.';
    if (COMMON.has(p.toLowerCase())) return 'That password is too common. Choose another one.';
    return '';
};

// express-validator: .custom(strongPassword)
exports.strongPassword = (value) => {
    const problem = exports.passwordProblem(value);
    if (problem) throw new Error(problem);
    return true;
};
