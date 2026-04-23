PRAGMA foreign_keys = OFF;

-- BEGIN TRANSACTION;

-- 1. 先把 devices 的 sceneId 暂存为 NULL（解除外键）
-- 但这样会违反外键... 

-- 更好的方法：先删外键约束，修改后再建

-- 或者用另一个方法：临时禁用外键
UPDATE devices SET sceneId = sceneId; -- 先触发更新

COMMIT;
-- PRAGMA foreign_keys = ON;