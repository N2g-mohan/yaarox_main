import mongoose from 'mongoose';
import User from '../models/User.js';

const MAX_RADIUS_KM = 10;

const publicUser = (user) => ({
  id: user._id,
  username: user.username,
  fullName: user.fullName,
  profilePicture: user.profilePicture,
  bio: user.bio,
  gender: user.gender,
});

export const updateLocation = async (req, res) => {
  try {
    const latitude = Number(req.body?.latitude);
    const longitude = Number(req.body?.longitude);

    if (!Number.isFinite(latitude) || !Number.isFinite(longitude) ||
        latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
      return res.status(400).json({ error: 'Valid latitude and longitude are required.' });
    }

    const user = await User.findByIdAndUpdate(
      req.user._id,
      {
        location: {
          type: 'Point',
          coordinates: [longitude, latitude],
          updatedAt: new Date(),
        },
      },
      { new: true, runValidators: true },
    ).select('_id location');

    return res.status(200).json({
      success: true,
      location: user.location,
    });
  } catch (error) {
    console.error('Location update error:', error.message);
    return res.status(500).json({ error: 'Unable to save location.' });
  }
};

export const resetLocation = async (req, res) => {
  try {
    await User.findByIdAndUpdate(req.user._id, { $unset: { location: 1 } });
    return res.status(200).json({ success: true, message: 'Location reset successfully.' });
  } catch (error) {
    console.error('Location reset error:', error.message);
    return res.status(500).json({ error: 'Unable to reset location.' });
  }
};

export const getNearbyUsers = async (req, res) => {
  try {
    const radiusKm = Math.min(Math.max(Number(req.query.radiusKm) || MAX_RADIUS_KM, 1), MAX_RADIUS_KM);
    const currentUser = await User.findById(req.user._id).select('location followingList');

    if (!currentUser?.location?.coordinates?.length) {
      return res.status(409).json({ error: 'Location is not set. Update your location first.' });
    }

    const excludedIds = [
      new mongoose.Types.ObjectId(req.user._id),
      ...(currentUser.followingList || []),
    ];
    const users = await User.find({
      _id: { $nin: excludedIds },
      status: 'active',
      location: {
        $near: {
          $geometry: {
            type: 'Point',
            coordinates: currentUser.location.coordinates,
          },
          $maxDistance: radiusKm * 1000,
        },
      },
    })
      .select('_id username fullName profilePicture bio gender')
      .limit(50)
      .lean();

    return res.status(200).json({
      success: true,
      radiusKm,
      users: users.map(publicUser),
    });
  } catch (error) {
    console.error('Nearby users error:', error.message);
    return res.status(500).json({ error: 'Unable to load nearby users.' });
  }
};
