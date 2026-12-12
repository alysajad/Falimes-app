const profileAvatars = {
  'woman': 'Woman',
  'woman_bun': 'High bun',
  'woman_bob': 'Short bob',
  'man': 'Man',
  'man_curls': 'Curly hair',
  'man_beard': 'Beard',
  'neutral': 'Neutral',
  'neutral_crop': 'Pixie cut',
  'neutral_wrap': 'Headwrap',
};
const profileGenders = {
  'female': 'Female',
  'male': 'Male',
  'non_binary': 'Non-binary',
  'prefer_not_to_say': 'Prefer not to say',
};

String normalizedPhone(String value) =>
    value.trim().replaceAll(RegExp(r'[\s()\-]'), '');
String? phoneError(String? value, {bool required = true}) {
  if (value == null || value.trim().isEmpty) {
    return required ? 'Enter a phone number.' : null;
  }
  if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalizedPhone(value))) {
    return 'Include + and country code (8–15 digits).';
  }
  return null;
}
