/** Shapes returned by natbokh backend (/api/v1/...). */

export type Meal = 'BREAKFAST' | 'LUNCH' | 'DINNER' | 'APPETIZER' | 'DESSERT';
export type Mood = 'FAST' | 'LIGHT' | 'FAMILY' | 'HEALTHY';

export const MEALS: { value: Meal; label: string; icon: string }[] = [
  { value: 'BREAKFAST', label: 'فطار', icon: 'wb_twilight' },
  { value: 'LUNCH', label: 'غدا', icon: 'wb_sunny' },
  { value: 'DINNER', label: 'عشا', icon: 'nightlight' },
  { value: 'APPETIZER', label: 'مقبلات', icon: 'tapas' },
  { value: 'DESSERT', label: 'حلو', icon: 'cake' },
];

export const MOODS: { value: Mood; label: string; icon: string }[] = [
  { value: 'FAST', label: 'سريع', icon: 'schedule' },
  { value: 'LIGHT', label: 'خفيف', icon: 'eco' },
  { value: 'FAMILY', label: 'للعيلة', icon: 'groups' },
  { value: 'HEALTHY', label: 'صحي', icon: 'monitor_heart' },
];

export const MEAL_LABEL: Record<Meal, string> = {
  BREAKFAST: 'فطار',
  LUNCH: 'غدا',
  DINNER: 'عشا',
  APPETIZER: 'مقبلات',
  DESSERT: 'حلو',
};
export const MOOD_LABEL: Record<Mood, string> = {
  FAST: 'سريع',
  LIGHT: 'خفيف',
  FAMILY: 'للعيلة',
  HEALTHY: 'صحي',
};

export const LEVELS = ['سهلة جدًا', 'سهلة', 'متوسطة', 'صعبة'];
export const UNITS = ['حبة', 'كيلو', 'جرام', 'كوب', 'ملعقة', 'معلقة صغيرة', 'علبة', 'رشة', 'فص', 'لتر'];

export interface DishIngredient {
  name: string;
  qty: number;
  unit: string;
}

export interface CookStep {
  text: string;
  seconds: number;
  uses: string[];
}

export interface Dish {
  id: string;
  name: string;
  subtitle: string | null;
  minutes: number;
  level: string;
  baseServings: number;
  moods: Mood[];
  meals: Meal[];
  cardColor: string;
  baseColor: string;
  toppingColor: string;
  cardImage: string | null;
  heroImage: string | null;
  ingredients: DishIngredient[];
  steps: CookStep[];
  active: boolean;
  /** Other names people use for it (طعمية: فلافل): search and AI dishes find it by them too. */
  aliases?: string[];
}

/** Body of POST/PUT /api/v1/admin/dishes */
export type DishRequest = Omit<Dish, 'id' | 'subtitle' | 'cardImage' | 'heroImage'> & {
  /** Left out for a new dish: the server makes the code. */
  id?: string;
  subtitle: string;
  cardImage: string;
  heroImage: string;
};

/** Ingredient group on the app's Home screen ("أقسام المكونات"). */
export type IngredientCategory = 'VEGETABLES' | 'PROTEIN' | 'DAIRY' | 'STARCHES' | 'LEGUMES' | 'SPICES';

/** Same order and names as the app's Home screen. */
export const CATEGORY_LABEL: Record<IngredientCategory, string> = {
  PROTEIN: 'بروتين',
  STARCHES: 'نشويات',
  LEGUMES: 'بقوليات',
  VEGETABLES: 'فاكهة وخضار',
  DAIRY: 'ألبان وجبن',
  SPICES: 'توابل وصلصات',
};

export interface AdminIngredient {
  id: number;
  name: string;
  emoji: string | null;
  staple: boolean;
  selectable: boolean;
  sortOrder: number;
  aliases: string[];
  usedInDishes: number;
  category: IngredientCategory | null;
  /** Uploaded photo (/api/v1/images/…); the app shows the emoji when there is none. */
  image: string | null;
}

export interface IngredientRequest {
  name: string;
  emoji: string;
  staple: boolean;
  selectable: boolean;
  sortOrder: number;
  aliases: string[];
  /** '' = no group (staples). */
  category: IngredientCategory | '';
  /** '' = no photo. */
  image: string;
}

/** What an uploaded photo belongs to (also the start of its file name on the server). */
export type ImageKind = 'dish' | 'ingredient' | 'category';

/** GET /api/v1/admin/categories: the picture of each ingredient group tile in the app. */
export interface CategoryImage {
  code: IngredientCategory;
  /** null = the app's own built-in picture. */
  image: string | null;
}

export interface Stats {
  dishes: number;
  activeDishes: number;
  ingredients: number;
  activeDishesPerMeal: Record<Meal, number>;
}

/** Saved AI dish lifecycle (see backend V3__ai_dishes.sql). */
export type AiDishStatus = 'PENDING' | 'TRUSTED' | 'REJECTED' | 'HIDDEN';

export const AI_STATUS_LABEL: Record<AiDishStatus, string> = {
  PENDING: 'مستنية',
  TRUSTED: 'موثوقة',
  REJECTED: 'مرفوضة',
  HIDDEN: 'مخفية',
};

/** GET /api/v1/admin/ai-dishes */
export interface AdminAiDish {
  id: string;
  provider: string;
  status: AiDishStatus;
  /** The admin chose the status: automatic rules won't change it. */
  adminLocked: boolean;
  timesSuggested: number;
  /** Devices that really cooked it to the end. */
  completions: number;
  likes: number;
  dislikes: number;
  createdAt: string;
  dish: Dish;
  /** One of our own dishes has the same name: the app shows ours instead. */
  inCatalog: boolean;
  /** The automatic check found it isn't an Egyptian home dish (so it was rejected). */
  notEgyptian: boolean;
}

/** A search in the app that found nothing (its words only), most searched first. */
export interface SearchMiss {
  key: string;
  query: string;
  times: number;
  firstAt: string;
  lastAt: string;
}

// ---- الإعدادات (settings stored in the database) ----

export type SettingType = 'INT' | 'DECIMAL' | 'TEXT' | 'CHOICE' | 'LIST' | 'ZONE' | 'SECRET' | 'PASSWORD';

export interface SettingView {
  key: string;
  type: SettingType;
  label: string;
  help: string | null;
  min: number | null;
  max: number | null;
  choices: string[];
  /** Null for secrets and passwords (never sent back). */
  value: string | null;
  secretSet: boolean;
  secretHint: string | null;
  unreadable: boolean;
}

export interface SettingGroup {
  id: string;
  label: string;
  settings: SettingView[];
}

export interface AiProviderView {
  id: string;
  label: string;
  type: 'openai' | 'ollama';
  enabled: boolean;
  baseUrl: string;
  apiKeySet: boolean;
  apiKeyHint: string | null;
  apiKeyUnreadable: boolean;
  model: string;
  timeoutSeconds: number;
  dailyLimit: number;
  maxConcurrent: number;
  maxTokens: number | null;
  extraBody: Record<string, string>;
  sortOrder: number;
}

export interface SettingsView {
  groups: SettingGroup[];
  providers: AiProviderView[];
  secretConfigured: boolean;
}

export interface SettingsUpdate {
  values: Record<string, string>;
  clearSecrets?: string[];
}

export interface AiProviderRequest {
  id?: string;
  label: string;
  type: string;
  enabled: boolean;
  baseUrl: string;
  /** Empty = keep the saved key. */
  apiKey?: string;
  clearApiKey?: boolean;
  model: string;
  timeoutSeconds: number;
  dailyLimit: number;
  maxConcurrent: number;
  maxTokens: number | null;
  extraBody: Record<string, string>;
  sortOrder?: number;
}

/** A rating from the app (GET /api/v1/admin/ratings). */
export interface AdminRating {
  id: number;
  dishId: string;
  dishName: string;
  stars: number;
  comment: string | null;
  /** The account's name; null when not logged in. */
  name: string | null;
  createdAt: string;
}
