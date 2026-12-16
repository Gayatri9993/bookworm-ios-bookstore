-- Sample catalogue. Safe to re-run (ON CONFLICT DO NOTHING).

INSERT INTO categories (name) VALUES
    ('Fiction'), ('Technology'), ('Non-Fiction'), ('Self-Help'), ('Cooking'), ('Kids')
ON CONFLICT (name) DO NOTHING;

INSERT INTO brands (name) VALUES
    ('Northwind Books'), ('Lighthouse Press'), ('Maple & Oak'), ('Bluebird Publishing')
ON CONFLICT (name) DO NOTHING;

INSERT INTO books (title, author, description, price_cents, rating, stock, delivery_days, cover_symbol, cover_color, category_id, brand_id)
SELECT v.title, v.author, v.description, v.price_cents, v.rating, v.stock, v.delivery_days, v.cover_symbol, v.cover_color,
       (SELECT id FROM categories WHERE name = v.category),
       (SELECT id FROM brands WHERE name = v.brand)
FROM (VALUES
    ('The Swift Craft', 'A. Rao', 'A practical guide to building modern apps with Swift and SwiftUI.', 2999, 4.7, 40, 3, 'swift', 'orange', 'Technology', 'Northwind Books'),
    ('Clean Architecture Basics', 'M. Fowler', 'Principles for structuring maintainable software systems.', 3450, 4.5, 25, 4, 'building.columns', 'indigo', 'Technology', 'Northwind Books'),
    ('Databases Demystified', 'K. Iyer', 'Relational modelling, SQL and PostgreSQL from first principles.', 3199, 4.6, 30, 4, 'cylinder.split.1x2', 'teal', 'Technology', 'Maple & Oak'),
    ('Thinking in APIs', 'D. Okafor', 'Designing, documenting and testing REST APIs with OpenAPI.', 2750, 4.2, 20, 5, 'network', 'blue', 'Technology', 'Lighthouse Press'),
    ('Midnight in Mumbai', 'S. Kapoor', 'A gripping thriller set across one sleepless night in the city.', 1499, 4.3, 50, 3, 'moon.stars', 'purple', 'Fiction', 'Bluebird Publishing'),
    ('The Last Lighthouse', 'E. Hart', 'A keeper, a storm and a secret that changes a small coastal town.', 1249, 4.1, 35, 5, 'lighthouse', 'teal', 'Fiction', 'Lighthouse Press'),
    ('Paper Lanterns', 'J. Ito', 'Three generations, one festival and the letters that connect them.', 1399, 4.4, 28, 6, 'flame', 'red', 'Fiction', 'Maple & Oak'),
    ('Sapiens of Tomorrow', 'Y. Levin', 'A look at how humanity may evolve in the next century.', 1800, 4.6, 45, 4, 'globe.europe.africa', 'green', 'Non-Fiction', 'Northwind Books'),
    ('The Quiet Ocean', 'N. Brandt', 'Stories from the researchers who explore the deep sea.', 1650, 4.2, 22, 5, 'water.waves', 'blue', 'Non-Fiction', 'Bluebird Publishing'),
    ('Mindful Mornings', 'L. Chen', 'Simple daily routines for focus, calm and productivity.', 1125, 4.0, 60, 2, 'sun.max', 'orange', 'Self-Help', 'Maple & Oak'),
    ('Deep Work Habits', 'C. Mehta', 'Build the habits that protect your attention in a noisy world.', 1349, 4.5, 38, 3, 'brain.head.profile', 'indigo', 'Self-Help', 'Northwind Books'),
    ('Cooking with Spice', 'R. Menon', 'Over 100 regional recipes with step-by-step instructions.', 2275, 4.8, 33, 4, 'fork.knife', 'red', 'Cooking', 'Lighthouse Press'),
    ('One-Pot Weeknights', 'T. Alvarez', 'Fast, low-cleanup dinners for busy households.', 1899, 4.3, 27, 3, 'frying.pan', 'orange', 'Cooking', 'Maple & Oak'),
    ('Tales for Little Dreamers', 'P. Allen', 'Illustrated bedtime stories for ages 3 to 7.', 999, 4.4, 70, 2, 'sparkles', 'blue', 'Kids', 'Bluebird Publishing'),
    ('The Curious Robot', 'F. Novak', 'A friendly robot learns what makes people laugh.', 1099, 4.6, 55, 3, 'gearshape.2', 'green', 'Kids', 'Lighthouse Press'),
    ('Dino Detectives', 'H. Park', 'A mystery-solving team of dinosaurs for early readers.', 899, 4.1, 65, 2, 'pawprint', 'purple', 'Kids', 'Northwind Books')
) AS v(title, author, description, price_cents, rating, stock, delivery_days, cover_symbol, cover_color, category, brand)
ON CONFLICT (title) DO NOTHING;
