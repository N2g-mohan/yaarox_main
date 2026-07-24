// In-memory user database for testing (until MongoDB is set up)
let users = [];

export const saveUser = (user) => {
  users.push(user);
};

export const findUserByUsername = (username) => {
  return users.find(u => u.username === username);
};

export const findUserByEmail = (email) => {
  return users.find(u => u.email === email);
};

export const findUserById = (id) => {
  return users.find(u => u.id === id);
};

export const getAllUsers = () => {
  return users;
};

export const clearAllUsers = () => {
  users = [];
};
