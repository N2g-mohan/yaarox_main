export const resolvePreferenceState = ({ currentInterested = false, currentNotInterested = false, action = '' }) => {
  const normalizedAction = String(action || '').trim().toLowerCase();

  if (normalizedAction === 'interested') {
    return {
      interested: true,
      notInterested: false,
    };
  }

  if (normalizedAction === 'not-interested') {
    return {
      interested: false,
      notInterested: true,
    };
  }

  return {
    interested: currentInterested,
    notInterested: currentNotInterested,
  };
};
