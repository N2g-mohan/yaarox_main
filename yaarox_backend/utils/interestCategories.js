export const INTEREST_CATEGORIES = [
  'Lifestyle',
  'Music',
  'Comedy',
  'Gaming',
  'Technology',
  'Education',
  'Fitness',
  'Food',
  'Travel',
  'Art & Design',
  'Business',
  'Fashion',
  'Pets',
  'Sports',
  'Entertainment',
];

export const DEFAULT_INTEREST_COUNT = 3;

export const normalizeInterests = (value) => {
  const values = Array.isArray(value) ? value : [];
  const normalized = values
    .map((item) => String(item ?? '').trim())
    .filter(Boolean)
    .map((item) => INTEREST_CATEGORIES.find(
      (category) => category.toLowerCase() === item.toLowerCase(),
    ) ?? item)
    .filter((item, index, items) => items.indexOf(item) === index);

  return normalized.length >= DEFAULT_INTEREST_COUNT
    ? normalized
    : pickDefaultInterests();
};

export const pickDefaultInterests = () => {
  return [...INTEREST_CATEGORIES]
    .sort(() => Math.random() - 0.5)
    .slice(0, DEFAULT_INTEREST_COUNT);
};
