/// Public domain models for apps. No JSON types leak past the mappers.
library;

export 'collection.dart';
export 'mappers.dart';
export 'pagination.dart';
export 'purity.dart';
export 'settings.dart';
export 'tag.dart';
export 'wallpaper.dart';

export '../enums/wallhaven_enums.dart'
    show
        WallhavenCategory,
        WallhavenPurity,
        WallhavenSorting,
        WallhavenOrder,
        WallhavenTopRange,
        WallhavenFileType,
        WallhavenColor,
        encodeCategories,
        encodePurities;
