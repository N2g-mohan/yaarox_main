import mongoose from 'mongoose';

const ChallengeCategoryMetaSchema = new mongoose.Schema(
  {
    id: {
      type: String,
      required: true,
      unique: true,
      trim: true,
    },
    title: {
      type: String,
      required: true,
    },
    tagline: {
      type: String,
      default: '',
    },
    subtitle: {
      type: String,
      default: '',
    },
    participants: {
      type: String,
      default: '10K',
    },
    challengesCount: {
      type: String,
      default: '50',
    },
    rating: {
      type: String,
      default: '4.8',
    },
    primaryColorHex: {
      type: String,
      default: '#7C4DFF',
    },
    secondaryColorHex: {
      type: String,
      default: '#00E5FF',
    },
    badgeBgColorHex: {
      type: String,
      default: '#332069',
    },
    categoryIconName: {
      type: String,
      default: 'code_rounded',
    },
    heroType: {
      type: String,
      default: 'tech',
    },
    order: {
      type: Number,
      default: 0,
    },
    isActive: {
      type: Boolean,
      default: true,
    },
  },
  { timestamps: true }
);

const ChallengeCategoryMeta = mongoose.model('ChallengeCategoryMeta', ChallengeCategoryMetaSchema);
export default ChallengeCategoryMeta;
