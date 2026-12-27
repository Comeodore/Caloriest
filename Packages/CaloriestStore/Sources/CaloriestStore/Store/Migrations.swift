import GRDB

nonisolated enum Migrations {

    static var all: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("0001_store") { db in
            try db.execute(sql: tables)
            try db.execute(sql: indexes)
        }
        for upgrade in Contract.upgrades {
            migrator.registerMigration("contract_\(upgrade.version)", migrate: upgrade.run)
        }
        return migrator
    }

    private static let tables = """
    CREATE TABLE profiles (
        singleton      INTEGER PRIMARY KEY DEFAULT 1 CHECK (singleton = 1),
        displayName    TEXT,
        sex            TEXT NOT NULL,
        dateOfBirth    TEXT NOT NULL,
        heightCm       REAL NOT NULL,
        activity       TEXT NOT NULL,
        goal           TEXT NOT NULL,
        targetWeightKg REAL,
        pacePercent    INTEGER,
        manualKcal     INTEGER,
        manualProteinG REAL,
        manualFatG     REAL,
        manualCarbsG   REAL
    ) STRICT;

    CREATE TABLE dailyTargets (
        firstDay TEXT NOT NULL PRIMARY KEY,
        kcal     INTEGER NOT NULL,
        proteinG REAL NOT NULL,
        fatG     REAL NOT NULL,
        carbsG   REAL NOT NULL
    ) STRICT;

    CREATE TABLE weights (
        day TEXT NOT NULL PRIMARY KEY,
        kg  REAL NOT NULL
    ) STRICT;

    CREATE TABLE foods (
        id                 BLOB NOT NULL PRIMARY KEY,
        inLibrary          INTEGER NOT NULL,
        name               TEXT NOT NULL,
        brand              TEXT,
        source             TEXT,
        catalogSlug        TEXT,
        hasImage           INTEGER NOT NULL,
        emoji              TEXT,
        barcode            TEXT,
        isLiquid           INTEGER NOT NULL,
        kcalPer100         REAL NOT NULL,
        proteinPer100      REAL,
        fatPer100          REAL,
        carbsPer100        REAL,
        servingG           REAL,
        packageG           REAL,
        lastUsedInRecipeAt INTEGER,
        createdAt          INTEGER NOT NULL
    ) STRICT;

    CREATE TABLE recipes (
        id            BLOB NOT NULL PRIMARY KEY,
        inLibrary     INTEGER NOT NULL,
        name          TEXT NOT NULL,
        description   TEXT,
        emoji         TEXT,
        photoId       TEXT,
        isLiquid      INTEGER NOT NULL,
        cookedWeightG REAL,
        createdAt     INTEGER NOT NULL
    ) STRICT;

    CREATE TABLE recipeIngredients (
        id       BLOB NOT NULL PRIMARY KEY,
        recipeId BLOB NOT NULL REFERENCES recipes (id) DEFERRABLE INITIALLY DEFERRED,
        position INTEGER NOT NULL,
        foodId   BLOB NOT NULL REFERENCES foods (id) DEFERRABLE INITIALLY DEFERRED,
        grams    REAL NOT NULL,
        UNIQUE (recipeId, position)
    ) STRICT;

    CREATE TABLE diaryEntries (
        id        BLOB NOT NULL PRIMARY KEY,
        day       TEXT NOT NULL,
        meal      TEXT NOT NULL,
        foodId    BLOB REFERENCES foods (id) DEFERRABLE INITIALLY DEFERRED,
        recipeId  BLOB REFERENCES recipes (id) DEFERRABLE INITIALLY DEFERRED,
        grams     REAL NOT NULL,
        kcal      REAL NOT NULL,
        proteinG  REAL,
        fatG      REAL,
        carbsG    REAL,
        createdAt INTEGER NOT NULL,
        CHECK ((foodId IS NULL) <> (recipeId IS NULL))
    ) STRICT;

    CREATE TABLE pendingChanges (
        position  INTEGER PRIMARY KEY AUTOINCREMENT,
        id        BLOB NOT NULL UNIQUE,
        subject   TEXT NOT NULL,
        change    TEXT NOT NULL,
        before    TEXT NOT NULL
    ) STRICT;

    CREATE TABLE syncState (
        singleton     INTEGER PRIMARY KEY DEFAULT 1 CHECK (singleton = 1),
        userId        BLOB NOT NULL,
        appleSub      TEXT NOT NULL,
        epoch         TEXT,
        knownRevision INTEGER,
        lineage       TEXT NOT NULL DEFAULT '{}',
        isMoving      INTEGER NOT NULL DEFAULT 0,
        isOutdated    INTEGER NOT NULL DEFAULT 0
    ) STRICT;
    """

    private static let indexes = """
    CREATE UNIQUE INDEX foodsLibraryBarcode ON foods (barcode) WHERE inLibrary AND barcode IS NOT NULL;
    CREATE UNIQUE INDEX foodsLibrarySlug ON foods (catalogSlug) WHERE inLibrary AND catalogSlug IS NOT NULL;
    CREATE INDEX foodsLastUsedInRecipe ON foods (lastUsedInRecipeAt) WHERE lastUsedInRecipeAt IS NOT NULL;
    CREATE INDEX recipesPhoto ON recipes (photoId) WHERE photoId IS NOT NULL;
    CREATE INDEX recipeIngredientsFood ON recipeIngredients (foodId);
    CREATE INDEX diaryEntriesDay ON diaryEntries (day, createdAt, id);
    CREATE INDEX diaryEntriesMeal ON diaryEntries (meal, foodId, recipeId, createdAt, id);
    CREATE INDEX diaryEntriesFood ON diaryEntries (foodId, createdAt, id, grams) WHERE foodId IS NOT NULL;
    CREATE INDEX diaryEntriesRecipe ON diaryEntries (recipeId, createdAt, id, grams) WHERE recipeId IS NOT NULL;
    """
}
