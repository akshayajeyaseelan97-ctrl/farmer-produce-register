-- ============================================================
-- Seed data for Farmer Producer Group Register
-- Realistic enough to make search/filter/ordering meaningful.
-- ============================================================

INSERT INTO members (name, phone, village, join_date, is_active) VALUES
('Ramesh Patil',    '9876543210', 'Karanja',   '2024-01-10', 1),
('Sunita Deshmukh',  '9876543211', 'Karanja',   '2024-01-12', 1),
('Vithal Jadhav',    '9876543212', 'Amravati',  '2024-02-01', 1),
('Kavita More',      '9876543213', 'Amravati',  '2024-02-15', 1),
('Ganesh Wagh',      '9876543214', 'Chandur',   '2024-03-05', 1),
('Anita Rathod',     '9876543215', 'Chandur',   '2024-03-20', 0);

INSERT INTO produce_types (name, unit, default_rate) VALUES
('Soybean',  'quintal', 4200),
('Cotton',   'quintal', 7100),
('Tur Dal',  'quintal', 8600),
('Orange',   'kg',      22);

INSERT INTO collections (member_id, produce_type_id, quantity, rate, amount, collection_date, notes) VALUES
(1, 1, 5.5,  4200, 5.5*4200,  '2026-07-01', 'First lot of the season'),
(1, 2, 3.0,  7100, 3.0*7100,  '2026-07-10', NULL),
(2, 1, 8.2,  4200, 8.2*4200,  '2026-07-02', NULL),
(3, 3, 2.0,  8600, 2.0*8600,  '2026-07-05', 'Slightly damp, rate adjusted'),
(3, 1, 4.0,  4200, 4.0*4200,  '2026-07-15', NULL),
(4, 4, 120,  22,   120*22,    '2026-07-18', NULL),
(5, 2, 6.4,  7100, 6.4*7100,  '2026-07-20', NULL),
(5, 1, 3.3,  4300, 3.3*4300,  '2026-07-22', 'Slight rate revision this week'),
(2, 4, 60,   22,   60*22,     '2026-07-23', NULL),
(4, 1, 7.0,  4200, 7.0*4200,  '2026-07-24', NULL);

-- Payment status history: most are still pending; a few have been marked paid.
INSERT INTO payment_status_history (collection_id, status, changed_at, changed_by) VALUES
(1, 'pending', '2026-07-01 10:00:00', 'operator'),
(1, 'paid',    '2026-07-05 09:00:00', 'secretary'),
(2, 'pending', '2026-07-10 11:00:00', 'operator'),
(3, 'pending', '2026-07-02 09:30:00', 'operator'),
(3, 'paid',    '2026-07-06 12:00:00', 'secretary'),
(4, 'pending', '2026-07-05 14:00:00', 'operator'),
(5, 'pending', '2026-07-15 10:15:00', 'operator'),
(6, 'pending', '2026-07-18 16:00:00', 'operator'),
(7, 'pending', '2026-07-20 09:00:00', 'operator'),
(8, 'pending', '2026-07-22 10:30:00', 'operator'),
(9, 'pending', '2026-07-23 11:45:00', 'operator'),
(10,'pending', '2026-07-24 08:00:00', 'operator');
