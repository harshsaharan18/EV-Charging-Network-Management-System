-- =====================================================================
-- EV CHARGING NETWORK MANAGEMENT SYSTEM - COMPLETE PROJECT SQL
-- Phase 3 (schema, data, queries, constraints, triggers)
-- Fourth Evaluation (8 MySQL stored programs)
-- MySQL 8.0.46, run in MySQL Workbench
--
-- RUN ORDER
--   Sections 1-6 : whole block can run in one go (Ctrl+Shift+Enter).
--   Section 7    : evidence tests. Run each failing statement ALONE.
--   Section 8    : creates the 8 programs (run as one block).
--   Section 9    : runs the programs. Run RUN ALONE statements alone.
--
-- Tip: to run a single statement, click on it and press Ctrl+Enter.
--      To run a block, select it and press Ctrl+Shift+Enter.
-- =====================================================================
-- (Phase 3 script begins)
-- =====================================================================
-- DBMS Phase 3: Practical SQL implementation (MySQL 8.0.46)
--
-- HOW TO RUN IN MYSQL WORKBENCH
--   1. Run SECTION 1 to SECTION 3 in order (tables, sample data, queries).
--   2. Section 4 (constraint tests) and Section 5 (trigger tests) contain
--      statements that are SUPPOSED TO FAIL. Run each TEST block on its
--      own (select the block and press Ctrl+Shift+Enter), otherwise the
--      error stops the script.
--   3. Section 6 contains verification queries.
--
-- Table creation order (parents before children):
--   Customer, StationOperator, Technician, Tariff, Vehicle,
--   ChargingStation, ChargingPoint, TariffPeakHours,
--   TechnicianCertification, ChargingSession, Payment, Reservation,
--   MaintenanceRecord
-- =====================================================================


-- =====================================================================
-- SECTION 1: DATABASE AND TABLES
-- =====================================================================

-- WARNING: this deletes the database if it already exists (fresh start).
DROP DATABASE IF EXISTS EVChargingNetwork;
CREATE DATABASE EVChargingNetwork;
USE EVChargingNetwork;

-- Workbench safe-update mode blocks UPDATE/DELETE without a key column.
-- This script uses some UPDATE/DELETE statements that filter on other columns,
-- so safe-update mode is switched off for this session.
SET SQL_SAFE_UPDATES = 0;

-- ---------------------------------------------------------------------
-- 1.1 Customer: people who use the charging network
-- Email is NOT NULL UNIQUE, so it is an alternate key.
-- ---------------------------------------------------------------------
CREATE TABLE Customer (
    CustomerID       INT AUTO_INCREMENT PRIMARY KEY,
    FirstName        VARCHAR(50)  NOT NULL,
    LastName         VARCHAR(50)  NOT NULL,
    Email            VARCHAR(100) NOT NULL UNIQUE,
    Phone            VARCHAR(20),
    Street           VARCHAR(150),
    City             VARCHAR(50),
    State            VARCHAR(50),
    PostalCode       VARCHAR(10),
    RegistrationDate DATE         NOT NULL,
    AccountStatus    VARCHAR(20)  NOT NULL DEFAULT 'Active'
);

-- ---------------------------------------------------------------------
-- 1.2 StationOperator: organisation that runs charging stations
-- ---------------------------------------------------------------------
CREATE TABLE StationOperator (
    OperatorID         INT AUTO_INCREMENT PRIMARY KEY,
    OperatorName       VARCHAR(100) NOT NULL,
    RegistrationNumber VARCHAR(50)  NOT NULL UNIQUE,
    Street             VARCHAR(150),
    City               VARCHAR(50),
    State              VARCHAR(50),
    PostalCode         VARCHAR(10),
    ContactPerson      VARCHAR(100),
    Phone              VARCHAR(20),
    Email              VARCHAR(100),
    OperatorStatus     VARCHAR(20)  NOT NULL DEFAULT 'Active'
);

-- ---------------------------------------------------------------------
-- 1.3 Technician: staff who maintain charging points
-- Email is UNIQUE but nullable: MySQL allows several NULLs, but it is
-- not a candidate key, so it is only a UNIQUE constraint here.
-- ---------------------------------------------------------------------
CREATE TABLE Technician (
    TechnicianID     INT AUTO_INCREMENT PRIMARY KEY,
    FirstName        VARCHAR(50) NOT NULL,
    LastName         VARCHAR(50) NOT NULL,
    Phone            VARCHAR(20),
    Email            VARCHAR(100) UNIQUE,
    Specialization   VARCHAR(100),
    EmploymentDate   DATE,
    EmploymentStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
    Shift            VARCHAR(30),
    SupervisorName   VARCHAR(100)
);

-- ---------------------------------------------------------------------
-- 1.4 Tariff: pricing rule used to charge sessions
-- ---------------------------------------------------------------------
CREATE TABLE Tariff (
    TariffID      INT AUTO_INCREMENT PRIMARY KEY,
    TariffName    VARCHAR(100) NOT NULL,
    PricePerUnit  DECIMAL(10,2) NOT NULL,
    Currency      CHAR(3)      NOT NULL DEFAULT 'INR',
    OffPeakPrice  DECIMAL(10,2),
    FixedFee      DECIMAL(10,2) NOT NULL DEFAULT 0,
    ValidFrom     DATE         NOT NULL,
    ValidTo       DATE,
    TariffStatus  VARCHAR(20)  NOT NULL DEFAULT 'Active',
    Description   TEXT,

    CONSTRAINT chk_tariff_price    CHECK (PricePerUnit >= 0),
    CONSTRAINT chk_offpeak_price   CHECK (OffPeakPrice IS NULL OR OffPeakPrice >= 0),
    CONSTRAINT chk_fixed_fee       CHECK (FixedFee >= 0),
    CONSTRAINT chk_tariff_dates    CHECK (ValidTo IS NULL OR ValidTo >= ValidFrom)
);

-- ---------------------------------------------------------------------
-- 1.5 Vehicle: an EV owned by one customer (OWNS, 1:1 on vehicle side)
-- VIN and LicensePlate are NOT NULL UNIQUE, so they are alternate keys.
-- ---------------------------------------------------------------------
CREATE TABLE Vehicle (
    VehicleID              INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID             INT NOT NULL,                 -- owner
    VIN                    VARCHAR(50)  NOT NULL UNIQUE,
    LicensePlate           VARCHAR(20)  NOT NULL UNIQUE,
    Manufacturer           VARCHAR(50),
    Model                  VARCHAR(50)  NOT NULL,
    ModelYear              SMALLINT,
    BatteryCapacity        DECIMAL(8,2),
    PreferredConnectorType VARCHAR(30),
    Color                  VARCHAR(30),
    RegistrationDate       DATE,
    VehicleStatus          VARCHAR(20)  NOT NULL DEFAULT 'Active',

    CONSTRAINT fk_vehicle_customer
        FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_vehicle_battery CHECK (BatteryCapacity IS NULL OR BatteryCapacity > 0),
    CONSTRAINT chk_vehicle_year    CHECK (ModelYear IS NULL OR ModelYear BETWEEN 1886 AND 2100)
);

-- ---------------------------------------------------------------------
-- 1.6 ChargingStation: site run by one operator (OPERATES)
-- ---------------------------------------------------------------------
CREATE TABLE ChargingStation (
    StationID        INT AUTO_INCREMENT PRIMARY KEY,
    OperatorID       INT NOT NULL,
    StationName      VARCHAR(100) NOT NULL,
    Street           VARCHAR(150),
    City             VARCHAR(50),
    State            VARCHAR(50),
    PostalCode       VARCHAR(10),
    Latitude         DECIMAL(10,7),
    Longitude        DECIMAL(10,7),
    InstallationDate DATE,
    StationStatus    VARCHAR(20) NOT NULL DEFAULT 'Active',
    PublicAccess     BOOLEAN     NOT NULL DEFAULT TRUE,

    CONSTRAINT fk_station_operator
        FOREIGN KEY (OperatorID) REFERENCES StationOperator(OperatorID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_station_latitude  CHECK (Latitude IS NULL OR Latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_station_longitude CHECK (Longitude IS NULL OR Longitude BETWEEN -180 AND 180)
);

-- ---------------------------------------------------------------------
-- 1.7 ChargingPoint: one charger at a station (CONTAINS)
-- (StationID, PointName) is UNIQUE and both columns are NOT NULL,
-- so it is an alternate key. SerialNumber is nullable: not a key.
-- ---------------------------------------------------------------------
CREATE TABLE ChargingPoint (
    PointID            INT AUTO_INCREMENT PRIMARY KEY,
    StationID          INT NOT NULL,
    PointName          VARCHAR(50)  NOT NULL,
    PowerRating        DECIMAL(8,2) NOT NULL,
    ConnectorType      VARCHAR(30)  NOT NULL,
    CurrentStatus      VARCHAR(20)  NOT NULL DEFAULT 'Available',
    InstallationDate   DATE,
    LastInspectionDate DATE,
    AvailabilityStart  TIME,
    AvailabilityEnd    TIME,
    ConnectorCount     INT          NOT NULL DEFAULT 1,
    Manufacturer       VARCHAR(50),
    SerialNumber       VARCHAR(100) UNIQUE,

    CONSTRAINT fk_point_station
        FOREIGN KEY (StationID) REFERENCES ChargingStation(StationID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_point_name_per_station UNIQUE (StationID, PointName),
    CONSTRAINT chk_point_power     CHECK (PowerRating > 0),
    CONSTRAINT chk_connector_count CHECK (ConnectorCount > 0),
    CONSTRAINT chk_point_status    CHECK (CurrentStatus IN ('Available','Occupied','Maintenance','Offline'))
);

-- ---------------------------------------------------------------------
-- 1.8 TariffPeakHours: multivalued attribute PeakHour of Tariff.
-- One row per peak period. Deleting a tariff deletes its peak rows.
-- ---------------------------------------------------------------------
CREATE TABLE TariffPeakHours (
    TariffID INT NOT NULL,
    PeakHour VARCHAR(50) NOT NULL,

    PRIMARY KEY (TariffID, PeakHour),
    CONSTRAINT fk_peak_tariff
        FOREIGN KEY (TariffID) REFERENCES Tariff(TariffID)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- 1.9 TechnicianCertification: multivalued attribute of Technician.
-- ---------------------------------------------------------------------
CREATE TABLE TechnicianCertification (
    TechnicianID  INT NOT NULL,
    Certification VARCHAR(100) NOT NULL,

    PRIMARY KEY (TechnicianID, Certification),
    CONSTRAINT fk_cert_technician
        FOREIGN KEY (TechnicianID) REFERENCES Technician(TechnicianID)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- ---------------------------------------------------------------------
-- 1.10 ChargingSession: one charging event (SESSION_U in the report)
-- CustomerID = the customer who STARTED the session (initiator).
-- VehicleID  = the vehicle used (its owner is in Vehicle.CustomerID).
-- Duration and CostCalculated are derived, so they are not stored.
-- ---------------------------------------------------------------------
CREATE TABLE ChargingSession (
    SessionID         INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID        INT NOT NULL,        -- initiator
    VehicleID         INT NOT NULL,
    PointID           INT NOT NULL,
    TariffID          INT NOT NULL,
    StartTime         DATETIME NOT NULL,
    EndTime           DATETIME,
    EnergyDelivered   DECIMAL(10,3),
    StartMeterReading DECIMAL(12,3),
    EndMeterReading   DECIMAL(12,3),
    SessionStatus     VARCHAR(20) NOT NULL DEFAULT 'Ongoing',
    ChargingMode      VARCHAR(30),
    CreatedDate       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_session_customer FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_session_vehicle  FOREIGN KEY (VehicleID)  REFERENCES Vehicle(VehicleID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_session_point    FOREIGN KEY (PointID)    REFERENCES ChargingPoint(PointID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_session_tariff   FOREIGN KEY (TariffID)   REFERENCES Tariff(TariffID)
        ON UPDATE CASCADE ON DELETE RESTRICT,

    CONSTRAINT chk_session_times  CHECK (EndTime IS NULL OR EndTime > StartTime),
    CONSTRAINT chk_session_energy CHECK (EnergyDelivered IS NULL OR EnergyDelivered >= 0),
    CONSTRAINT chk_session_meter  CHECK (StartMeterReading IS NULL OR EndMeterReading IS NULL
                                         OR EndMeterReading >= StartMeterReading),
    CONSTRAINT chk_session_status CHECK (SessionStatus IN ('Ongoing','Completed','Interrupted','Failed'))
);

-- ---------------------------------------------------------------------
-- 1.11 Payment: at most one payment per session (SessionID UNIQUE).
-- A session may have no payment yet, so Payment is optional.
-- ---------------------------------------------------------------------
CREATE TABLE Payment (
    PaymentID            INT AUTO_INCREMENT PRIMARY KEY,
    SessionID            INT NOT NULL UNIQUE,
    Amount               DECIMAL(10,2) NOT NULL,
    Currency             CHAR(3)       NOT NULL DEFAULT 'INR',
    PaymentDate          DATETIME,
    PaymentMethod        VARCHAR(30)   NOT NULL,
    PaymentStatus        VARCHAR(20)   NOT NULL DEFAULT 'Pending',
    TransactionReference VARCHAR(100)  UNIQUE,       -- nullable UNIQUE, not a key
    ReceiptNumber        VARCHAR(100),
    GatewayReference     VARCHAR(100),
    RefundAmount         DECIMAL(10,2) NOT NULL DEFAULT 0,
    RefundDate           DATETIME,

    CONSTRAINT fk_payment_session FOREIGN KEY (SessionID) REFERENCES ChargingSession(SessionID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_payment_amount CHECK (Amount >= 0),
    CONSTRAINT chk_refund_amount  CHECK (RefundAmount >= 0 AND RefundAmount <= Amount),
    CONSTRAINT chk_payment_status CHECK (PaymentStatus IN ('Pending','Completed','Failed','Refunded'))
);

-- ---------------------------------------------------------------------
-- 1.12 Reservation: a customer books a charging point for a time range
-- ---------------------------------------------------------------------
CREATE TABLE Reservation (
    ReservationID      INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID         INT NOT NULL,             -- booker
    PointID            INT NOT NULL,
    ScheduledStartTime DATETIME NOT NULL,
    ScheduledEndTime   DATETIME NOT NULL,
    ReservationStatus  VARCHAR(20) NOT NULL DEFAULT 'Pending',
    CreatedDate        DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CancelledDate      DATETIME,
    CancellationReason VARCHAR(255),
    BookingSource      VARCHAR(30),
    Notes              TEXT,

    CONSTRAINT fk_reservation_customer FOREIGN KEY (CustomerID) REFERENCES Customer(CustomerID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_reservation_point    FOREIGN KEY (PointID)    REFERENCES ChargingPoint(PointID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_reservation_times  CHECK (ScheduledEndTime > ScheduledStartTime),
    CONSTRAINT chk_reservation_status CHECK (ReservationStatus IN
        ('Pending','Confirmed','Cancelled','Completed','NoShow'))
);

-- ---------------------------------------------------------------------
-- 1.13 MaintenanceRecord: repair/maintenance job on a point by a technician
-- ---------------------------------------------------------------------
CREATE TABLE MaintenanceRecord (
    MaintenanceID     INT AUTO_INCREMENT PRIMARY KEY,
    PointID           INT NOT NULL,
    TechnicianID      INT NOT NULL,
    MaintenanceDate   DATETIME NOT NULL,
    IssueType         VARCHAR(100) NOT NULL,
    Description       TEXT,
    ActionTaken       TEXT,
    ResolutionDate    DATETIME,
    MaintenanceStatus VARCHAR(20) NOT NULL DEFAULT 'Pending',
    CostAmount        DECIMAL(10,2),
    PartsUsed         TEXT,
    Priority          VARCHAR(20),
    Notes             TEXT,

    CONSTRAINT fk_maint_point      FOREIGN KEY (PointID)      REFERENCES ChargingPoint(PointID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_maint_technician FOREIGN KEY (TechnicianID) REFERENCES Technician(TechnicianID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_maint_dates CHECK (ResolutionDate IS NULL OR ResolutionDate >= MaintenanceDate),
    CONSTRAINT chk_maint_cost  CHECK (CostAmount IS NULL OR CostAmount >= 0)
);

-- Quick check: 13 tables should be listed.
SHOW TABLES;


-- =====================================================================
-- SECTION 2: SAMPLE INSERT STATEMENTS
-- Insert in dependency order. Every foreign key refers to a row that
-- was inserted earlier in this section.
-- =====================================================================

-- 2.1 Customers (6). Customer 5 has a vehicle but no sessions.
INSERT INTO Customer (FirstName, LastName, Email, Phone, Street, City, State, PostalCode, RegistrationDate) VALUES
('Aarav',  'Sharma', 'aarav.sharma@mail.com',  '+91-9810011001', '12 MG Road',        'Gurugram', 'Haryana',   '122002', '2025-01-10'),
('Priya',  'Verma',  'priya.verma@mail.com',   '+91-9810011002', '45 Sector 17',      'Chandigarh','Chandigarh','160017', '2025-02-14'),
('Rohan',  'Mehta',  'rohan.mehta@mail.com',   '+91-9810011003', '8 Baner Road',      'Pune',     'Maharashtra','411045', '2025-03-03'),
('Sneha',  'Iyer',   'sneha.iyer@mail.com',    '+91-9810011004', '21 Indiranagar',    'Bengaluru','Karnataka', '560038', '2025-04-22'),
('Karan',  'Singh',  'karan.singh@mail.com',   '+91-9810011005', '7 Civil Lines',     'Delhi',    'Delhi',     '110054', '2025-06-05'),
('Meera',  'Nair',   'meera.nair@mail.com',    '+91-9810011006', '30 Park Street',    'Kolkata',  'West Bengal','700016','2025-07-19');

-- 2.2 Station operators (2)
INSERT INTO StationOperator (OperatorName, RegistrationNumber, Street, City, State, PostalCode, ContactPerson, Phone, Email) VALUES
('GreenVolt Charging Pvt Ltd', 'U31100DL2022PTC400001', '5 Cyber City', 'Gurugram', 'Haryana', '122002', 'Neha Kapoor', '+91-1244001001', 'ops@greenvolt.in'),
('VoltPoint Mobility LLP',     'U31200KA2023PLC410002', '9 Outer Ring Road', 'Bengaluru', 'Karnataka', '560103', 'Vikram Rao', '+91-8040002002', 'support@voltpoint.in');

-- 2.3 Charging stations (3). OperatorID 1 runs two stations, operator 2 runs one.
INSERT INTO ChargingStation (OperatorID, StationName, Street, City, State, PostalCode, Latitude, Longitude, InstallationDate, StationStatus, PublicAccess) VALUES
(1, 'Cyber Hub Charging Station',   'DLF Cyber Hub Parking', 'Gurugram',  'Haryana',   '122002', 28.4949000, 77.0883000, '2024-05-01', 'Active', TRUE),
(1, 'Connaught Place Fast Charge',  'Block F, Connaught Place', 'New Delhi', 'Delhi', '110001', 28.6315000, 77.2167000, '2024-08-15', 'Active', TRUE),
(2, 'Koramangala Park Hub',         '80 Feet Road', 'Bengaluru', 'Karnataka', '560095', 12.9352000, 77.6245000, '2025-01-20', 'Active', TRUE);

-- 2.4 Charging points (7). P5 is under maintenance (used to test triggers).
INSERT INTO ChargingPoint (StationID, PointName, PowerRating, ConnectorType, CurrentStatus, InstallationDate, LastInspectionDate, AvailabilityStart, AvailabilityEnd, ConnectorCount, Manufacturer, SerialNumber) VALUES
(1, 'CH1-A01', 60.00, 'CCS2',    'Available',   '2024-05-01', '2026-09-01', '00:00:00', '23:59:00', 1, 'ABB',       'SN-CH1-A01'),
(1, 'CH1-A02', 60.00, 'CCS2',    'Available',   '2024-05-01', '2026-09-01', '00:00:00', '23:59:00', 1, 'ABB',       'SN-CH1-A02'),
(1, 'CH1-B01',  7.20, 'Type2',   'Available',   '2024-05-01', '2026-08-15', '06:00:00', '23:00:00', 1, 'Schneider', NULL),
(2, 'CP-F01', 50.00, 'CCS2',     'Available',   '2024-08-15', '2026-07-30', '00:00:00', '23:59:00', 1, 'Tata Power', 'SN-CP-F01'),
(2, 'CP-F02', 50.00, 'CHAdeMO',  'Maintenance', '2024-08-15', '2026-09-20', '00:00:00', '23:59:00', 1, 'Tata Power', 'SN-CP-F02'),
(3, 'KP-01',  30.00, 'CCS2',     'Available',   '2025-01-20', '2026-06-10', '00:00:00', '23:59:00', 1, 'Delta',     'SN-KP-01'),
(3, 'KP-02',   7.40, 'Type2',    'Available',   '2025-01-20', '2026-06-10', '06:00:00', '22:00:00', 1, 'Delta',     'SN-KP-02');

-- 2.5 Tariffs (3)
INSERT INTO Tariff (TariffName, PricePerUnit, Currency, OffPeakPrice, FixedFee, ValidFrom, ValidTo, TariffStatus, Description) VALUES
('Standard Rate',        12.50, 'INR',  9.00,  0.00, '2026-01-01', NULL,         'Active', 'Default rate per kWh'),
('Weekend Saver',        10.00, 'INR',  8.00,  0.00, '2026-04-01', '2026-12-31', 'Active', 'Lower rate for weekend charging'),
('Fast Charge Premium',  18.00, 'INR', 15.00, 20.00, '2026-06-01', NULL,         'Active', 'DC fast charging with session fee');

-- 2.6 Tariff peak hours (multivalued): several rows per tariff.
INSERT INTO TariffPeakHours (TariffID, PeakHour) VALUES
(1, '06:00-10:00'),
(1, '18:00-22:00'),
(2, '18:00-21:00'),
(3, '08:00-11:00'),
(3, '17:00-21:00'),
(3, '22:00-23:30');

-- 2.7 Vehicles (6). Customer 1 owns two vehicles. Customer 5 owns a car
-- that is never charged.
INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Manufacturer, Model, ModelYear, BatteryCapacity, PreferredConnectorType, Color, RegistrationDate) VALUES
(1, 'MA3EYDE32LU000001', 'DL8CAB1001', 'Tata Motors', 'Nexon EV',              2024, 30.20, 'CCS2',  'White', '2025-01-12'),
(1, 'MA3EYDE32LU000002', 'DL8CAB1002', 'MG Motor',   'ZS EV',                  2023, 50.30, 'CCS2',  'Blue',  '2025-02-01'),
(2, 'MA3EYDE32LU000003', 'CH01AB2003', 'Hyundai',    'Kona Electric',          2024, 39.20, 'CCS2',  'Black', '2025-02-20'),
(3, 'MA3EYDE32LU000004', 'MH12CD3004', 'Mahindra',   'XUV400 EV',              2025, 39.40, 'CCS2',  'Grey',  '2025-03-10'),
(4, 'LJ1EEBAC0N0000005', 'KA05EF4005', 'BYD',        'Atto 3',                 2024, 60.50, 'CCS2',  'Red',   '2025-05-02'),
(5, 'MA3EYDE32LU000006', 'DL3GH5006',  'Tata Motors', 'Tiago EV',              2023, 24.00, 'Type2', 'Silver','2025-06-15');

-- 2.8 Technicians (3). Technician 3 has no certification yet.
INSERT INTO Technician (FirstName, LastName, Phone, Email, Specialization, EmploymentDate, EmploymentStatus, Shift, SupervisorName) VALUES
('Amit',   'Yadav',  '+91-9000011001', 'amit.yadav@gridtech.in',  'Electrical', '2021-03-15', 'Active', 'Morning', 'Rakesh Gupta'),
('Ritu',   'Bansal', '+91-9000011002', 'ritu.bansal@gridtech.in', 'Software',   '2022-07-01', 'Active', 'Evening', 'Rakesh Gupta'),
('Suresh', 'Patel',  '+91-9000011003', NULL,                      'Hardware',   '2019-11-10', 'Active', 'Morning', 'Rakesh Gupta');

-- 2.9 Technician certifications (multivalued)
INSERT INTO TechnicianCertification (TechnicianID, Certification) VALUES
(1, 'High Voltage Safety'),
(1, 'DC Fast Charging Certified'),
(1, 'Electrical Safety Level 2'),
(2, 'OCPP Software Support'),
(2, 'Network Diagnostics');

-- 2.10 Charging sessions (8).
-- Session 5: customer 3 (initiator) charges using customer 1's vehicle.
-- Session 7: the only ONGOING session (no payment yet).
-- Sessions 6, 7 and 8 have no payment.
INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, EndTime, EnergyDelivered, StartMeterReading, EndMeterReading, SessionStatus, ChargingMode, CreatedDate) VALUES
(1, 1, 1, 1, '2026-10-01 07:30:00', '2026-10-01 08:15:00', 18.500, 1200.000, 1218.500, 'Completed',  'DC Fast', '2026-10-01 07:25:00'),
(1, 2, 4, 3, '2026-10-03 19:00:00', '2026-10-03 19:40:00', 22.000,  500.000,  522.000, 'Completed',  'DC Fast', '2026-10-03 18:55:00'),
(2, 3, 2, 1, '2026-10-05 10:00:00', '2026-10-05 11:10:00', 35.200,  800.000,  835.200, 'Completed',  'DC Fast', '2026-10-05 09:55:00'),
(3, 4, 6, 2, '2026-10-06 12:00:00', '2026-10-06 12:45:00', 28.000,  300.000,  328.000, 'Completed',  'DC Fast', '2026-10-06 11:55:00'),
(3, 1, 1, 1, '2026-10-07 20:00:00', '2026-10-07 21:30:00',  6.800, 1218.500, 1225.300, 'Completed',  'AC Slow', '2026-10-07 19:55:00'),
(4, 5, 4, 1, '2026-10-08 09:00:00', '2026-10-08 09:50:00', 30.000,  700.000,  730.000, 'Completed',  'DC Fast', '2026-10-08 08:55:00'),
(2, 3, 1, 1, '2026-11-06 18:00:00', NULL,                  NULL,   900.000,  NULL,    'Ongoing',    'AC Slow', '2026-11-06 17:55:00'),
(4, 5, 2, 1, '2026-10-09 14:00:00', '2026-10-09 14:20:00',  4.000,  200.000,  204.000, 'Interrupted','DC Fast', '2026-10-09 13:55:00');

-- 2.11 Payments (5). Only completed or refunded sessions have payments.
-- Amount = EnergyDelivered x PricePerUnit (+ FixedFee for tariff 3).
INSERT INTO Payment (SessionID, Amount, Currency, PaymentDate, PaymentMethod, PaymentStatus, TransactionReference, ReceiptNumber, GatewayReference, RefundAmount, RefundDate) VALUES
(1, 231.25, 'INR', '2026-10-01 08:20:00', 'UPI',        'Completed', 'TXN-UPI-0001',  'RCPT-0001', 'RAZ-9001', 0.00,  NULL),
(2, 416.00, 'INR', '2026-10-03 19:45:00', 'Card',       'Completed', 'TXN-CARD-0002', 'RCPT-0002', 'RAZ-9002', 0.00,  NULL),
(3, 440.00, 'INR', '2026-10-05 11:15:00', 'Netbanking', 'Completed', 'TXN-NB-0003',   'RCPT-0003', 'RAZ-9003', 0.00,  NULL),
(4, 280.00, 'INR', '2026-10-06 12:50:00', 'Wallet',     'Completed', 'TXN-WAL-0004',  'RCPT-0004', 'RAZ-9004', 0.00,  NULL),
(5,  85.00, 'INR', '2026-10-07 21:35:00', 'UPI',        'Refunded',  'TXN-UPI-0005',  'RCPT-0005', 'RAZ-9005', 85.00, '2026-10-10 10:00:00');

-- 2.12 Reservations (6). Two are CANCELLED on purpose: cancelled
-- bookings do not block a time slot (see the trigger in Section 5).
INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus, CancelledDate, CancellationReason, BookingSource, Notes) VALUES
(1, 2, '2026-10-15 09:00:00', '2026-10-15 10:00:00', 'Confirmed', NULL,                 NULL,                     'App',  'Morning charge before office'),
(2, 2, '2026-10-15 10:30:00', '2026-10-15 11:30:00', 'Pending',   NULL,                 NULL,                     'Web',  NULL),
(3, 1, '2026-10-20 07:00:00', '2026-10-20 08:00:00', 'Cancelled', '2026-10-18 09:00:00','Plans changed',          'App',  NULL),
(4, 4, '2026-11-10 18:00:00', '2026-11-10 19:00:00', 'Confirmed', NULL,                 NULL,                     'App',  'Evening fast charge'),
(6, 6, '2026-11-12 08:00:00', '2026-11-12 09:00:00', 'Pending',   NULL,                 NULL,                     'Web',  NULL),
(1, 2, '2026-10-15 09:30:00', '2026-10-15 10:15:00', 'Cancelled', '2026-10-14 20:00:00','Duplicate booking',      'App',  'Cancelled duplicate');

-- 2.13 Maintenance records (3). Point 5 is in Maintenance now.
INSERT INTO MaintenanceRecord (PointID, TechnicianID, MaintenanceDate, IssueType, Description, ActionTaken, ResolutionDate, MaintenanceStatus, CostAmount, PartsUsed, Priority, Notes) VALUES
(5, 1, '2026-09-20 09:00:00', 'Connector pin damage', 'Pin 3 of the connector was bent',      'Connector assembly replaced', '2026-09-22 16:00:00', 'Resolved',   8500.00, 'CHAdeMO connector assembly', 'High',   NULL),
(1, 2, '2026-08-02 11:00:00', 'Software',             'Firmware update failed on charger',    'Firmware reinstalled',       '2026-08-02 13:30:00', 'Resolved',      0.00, NULL,                        'Medium', NULL),
(5, 1, '2026-10-25 10:00:00', 'Electrical',           'Intermittent power drop during charge', 'Cable and breaker under inspection', NULL,                 'InProgress',   NULL, NULL,                        'High',   'Point stays in maintenance');

-- Successful inserts done. Quick row counts:
SELECT 'Customer' AS TableName, COUNT(*) AS Rows_ FROM Customer
UNION ALL SELECT 'StationOperator', COUNT(*) FROM StationOperator
UNION ALL SELECT 'Technician', COUNT(*) FROM Technician
UNION ALL SELECT 'Tariff', COUNT(*) FROM Tariff
UNION ALL SELECT 'Vehicle', COUNT(*) FROM Vehicle
UNION ALL SELECT 'ChargingStation', COUNT(*) FROM ChargingStation
UNION ALL SELECT 'ChargingPoint', COUNT(*) FROM ChargingPoint
UNION ALL SELECT 'TariffPeakHours', COUNT(*) FROM TariffPeakHours
UNION ALL SELECT 'TechnicianCertification', COUNT(*) FROM TechnicianCertification
UNION ALL SELECT 'ChargingSession', COUNT(*) FROM ChargingSession
UNION ALL SELECT 'Payment', COUNT(*) FROM Payment
UNION ALL SELECT 'Reservation', COUNT(*) FROM Reservation
UNION ALL SELECT 'MaintenanceRecord', COUNT(*) FROM MaintenanceRecord;


-- =====================================================================
-- SECTION 3: JOIN AND AGGREGATE QUERIES
-- =====================================================================

-- Q1. Customers with their vehicles (customers without vehicles still shown)
SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
       v.VehicleID, v.Model, v.LicensePlate
FROM Customer c
LEFT JOIN Vehicle v ON v.CustomerID = c.CustomerID
ORDER BY c.CustomerID, v.VehicleID;

-- Q2. Station operators with their charging stations
SELECT o.OperatorID, o.OperatorName, s.StationID, s.StationName, s.City
FROM StationOperator o
LEFT JOIN ChargingStation s ON s.OperatorID = o.OperatorID
ORDER BY o.OperatorID, s.StationID;

-- Q3. Charging stations with their charging points
SELECT s.StationName, p.PointID, p.PointName, p.ConnectorType, p.PowerRating, p.CurrentStatus
FROM ChargingStation s
JOIN ChargingPoint p ON p.StationID = s.StationID
ORDER BY s.StationName, p.PointName;

-- Q4. Charging sessions with customer (initiator) and vehicle details
SELECT cs.SessionID, CONCAT(c.FirstName, ' ', c.LastName) AS InitiatedBy,
       v.Model AS VehicleModel, v.LicensePlate, cs.StartTime, cs.SessionStatus
FROM ChargingSession cs
JOIN Customer c ON c.CustomerID = cs.CustomerID
JOIN Vehicle  v ON v.VehicleID  = cs.VehicleID
ORDER BY cs.SessionID;

-- Q5. Charging sessions with charging point and station details
SELECT cs.SessionID, p.PointName, s.StationName, s.City, cs.EnergyDelivered
FROM ChargingSession cs
JOIN ChargingPoint p ON p.PointID   = cs.PointID
JOIN ChargingStation s ON s.StationID = p.StationID
ORDER BY cs.SessionID;

-- Q6. Charging sessions with tariff information
SELECT cs.SessionID, t.TariffName, t.PricePerUnit, t.FixedFee, cs.EnergyDelivered
FROM ChargingSession cs
JOIN Tariff t ON t.TariffID = cs.TariffID
ORDER BY cs.SessionID;

-- Q7. Sessions with their payments. LEFT JOIN keeps sessions without a payment.
SELECT cs.SessionID, cs.SessionStatus, p.PaymentID, p.Amount, p.PaymentStatus
FROM ChargingSession cs
LEFT JOIN Payment p ON p.SessionID = cs.SessionID
ORDER BY cs.SessionID;

-- Q7b. Only the sessions that have NO payment (anti-join pattern)
SELECT cs.SessionID, cs.SessionStatus, cs.StartTime
FROM ChargingSession cs
LEFT JOIN Payment p ON p.SessionID = cs.SessionID
WHERE p.PaymentID IS NULL;

-- Q8. Customers with their reservations (LEFT JOIN keeps customers with none)
SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
       r.ReservationID, r.PointID, r.ScheduledStartTime, r.ReservationStatus
FROM Customer c
LEFT JOIN Reservation r ON r.CustomerID = c.CustomerID
ORDER BY c.CustomerID, r.ScheduledStartTime;

-- Q9. Technicians with their maintenance records
SELECT t.TechnicianID, CONCAT(t.FirstName, ' ', t.LastName) AS TechnicianName,
       m.MaintenanceID, m.PointID, m.IssueType, m.MaintenanceStatus
FROM Technician t
LEFT JOIN MaintenanceRecord m ON m.TechnicianID = t.TechnicianID
ORDER BY t.TechnicianID, m.MaintenanceDate;

-- Q10. Charging points with their maintenance history
SELECT p.PointID, p.PointName, m.MaintenanceID, m.MaintenanceDate,
       m.IssueType, m.MaintenanceStatus, m.CostAmount
FROM ChargingPoint p
LEFT JOIN MaintenanceRecord m ON m.PointID = p.PointID
ORDER BY p.PointID, m.MaintenanceDate;

-- Q11. Tariffs with their peak hours
SELECT t.TariffID, t.TariffName, pk.PeakHour
FROM Tariff t
LEFT JOIN TariffPeakHours pk ON pk.TariffID = t.TariffID
ORDER BY t.TariffID, pk.PeakHour;

-- Q12. Technicians with their certifications
SELECT t.TechnicianID, CONCAT(t.FirstName, ' ', t.LastName) AS TechnicianName,
       tc.Certification
FROM Technician t
LEFT JOIN TechnicianCertification tc ON tc.TechnicianID = t.TechnicianID
ORDER BY t.TechnicianID, tc.Certification;

-- ---------------------------------------------------------------------
-- Aggregate queries (GROUP BY, HAVING)
-- ---------------------------------------------------------------------

-- A1. Energy delivered and revenue per station (only stations with paid sessions)
SELECT s.StationName,
       COUNT(cs.SessionID)     AS PaidSessions,
       SUM(cs.EnergyDelivered) AS TotalEnergy_kWh,
       SUM(pay.Amount)         AS TotalRevenue
FROM ChargingStation s
JOIN ChargingPoint p   ON p.StationID = s.StationID
JOIN ChargingSession cs ON cs.PointID = p.PointID
JOIN Payment pay        ON pay.SessionID = cs.SessionID
GROUP BY s.StationName
HAVING SUM(pay.Amount) > 0
ORDER BY TotalRevenue DESC;

-- A2. Customers who started at least 2 sessions
SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
       COUNT(cs.SessionID) AS SessionsStarted
FROM Customer c
JOIN ChargingSession cs ON cs.CustomerID = c.CustomerID
GROUP BY c.CustomerID, c.FirstName, c.LastName
HAVING COUNT(cs.SessionID) >= 2;

-- A3. Charging points with more than one reservation
SELECT p.PointID, p.PointName, COUNT(r.ReservationID) AS Bookings
FROM ChargingPoint p
JOIN Reservation r ON r.PointID = p.PointID
GROUP BY p.PointID, p.PointName
HAVING COUNT(r.ReservationID) > 1;

-- A4. Number of charging points per station
SELECT s.StationID, s.StationName, COUNT(p.PointID) AS NumberOfPoints
FROM ChargingStation s
LEFT JOIN ChargingPoint p ON p.StationID = s.StationID
GROUP BY s.StationID, s.StationName
ORDER BY s.StationID;

-- A5. Maintenance cost per technician (only technicians with a cost)
SELECT t.TechnicianID, CONCAT(t.FirstName, ' ', t.LastName) AS TechnicianName,
       COUNT(m.MaintenanceID) AS Jobs, SUM(m.CostAmount) AS TotalCost
FROM Technician t
JOIN MaintenanceRecord m ON m.TechnicianID = t.TechnicianID
GROUP BY t.TechnicianID, t.FirstName, t.LastName
HAVING SUM(m.CostAmount) > 0;

-- A6. Average peak-hour count per tariff (tariffs with 2 or more peak periods)
SELECT t.TariffID, t.TariffName, COUNT(pk.PeakHour) AS PeakPeriods
FROM Tariff t
JOIN TariffPeakHours pk ON pk.TariffID = t.TariffID
GROUP BY t.TariffID, t.TariffName
HAVING COUNT(pk.PeakHour) >= 2;


-- ---------------------------------------------------------------------
-- Cleanup: removes the extra customer that an earlier duplicate-email
-- attempt may have left behind (email with @gmail.com). Safe to run
-- when the row does not exist.
-- ---------------------------------------------------------------------
DELETE FROM Customer WHERE Email = 'aarav.sharma@gmail.com';

-- =====================================================================
-- SECTION 4: CONSTRAINT TESTS
-- Each TEST block is SUPPOSED TO FAIL. Run one block at a time.
-- The expected error number is written in each block.
-- =====================================================================

-- T1. Duplicate email. EXPECTED: FAIL, error 1062 (Duplicate entry).
-- TEST: INSERT INTO Customer (FirstName, LastName, Email, RegistrationDate)
--       VALUES ('Dup', 'Email', 'aarav.sharma@mail.com', '2026-01-01');

-- T2. Duplicate VIN. EXPECTED: FAIL, error 1062.
-- TEST: INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model)
--       VALUES (2, 'MA3EYDE32LU000001', 'DL9ZZ9999', 'Test Model');

-- T3. Invalid foreign key (customer 999 does not exist). EXPECTED: FAIL, error 1452.
-- TEST: INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model)
--       VALUES (999, 'MA3EYDE32LU000099', 'DL9ZZ9998', 'Test Model');

-- T4. Negative battery capacity. EXPECTED: FAIL, error 3819 (check constraint).
-- TEST: INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model, BatteryCapacity)
--       VALUES (2, 'MA3EYDE32LU000098', 'DL9ZZ9997', 'Test Model', -5.00);

-- T5. Session end time before start time. EXPECTED: FAIL, error 3819.
-- TEST: INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, EndTime, SessionStatus)
--       VALUES (2, 3, 1, 1, '2026-10-10 10:00:00', '2026-10-10 09:00:00', 'Completed');
--     (SessionStatus is set to Completed so the point-busy trigger does not fire first.)

-- T6. Negative payment amount. EXPECTED: FAIL, error 3819.
--     Session 8 has no payment, so the duplicate-SessionID rule is not the reason.
-- TEST: INSERT INTO Payment (SessionID, Amount, PaymentMethod)
--       VALUES (8, -10.00, 'UPI');

-- T7. Duplicate charging-point name in the same station.
--     EXPECTED: FAIL, error 1062 (uq_point_name_per_station).
-- TEST: INSERT INTO ChargingPoint (StationID, PointName, PowerRating, ConnectorType)
--       VALUES (1, 'CH1-A01', 30.00, 'CCS2');

-- T8. Reservation with end time before start time. EXPECTED: FAIL, error 3819.
-- TEST: INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime)
--       VALUES (2, 3, '2026-12-01 10:00:00', '2026-12-01 09:00:00');

-- T9 (optional). Same station, same name in a DIFFERENT station is allowed.
--     EXPECTED: SUCCEED. The UNIQUE rule is per station only.
INSERT INTO ChargingPoint (StationID, PointName, PowerRating, ConnectorType)
VALUES (3, 'CH1-A01', 30.00, 'CCS2');
-- Remove the test row again:
DELETE FROM ChargingPoint WHERE StationID = 3 AND PointName = 'CH1-A01';


-- =====================================================================
-- SECTION 5: TRIGGERS FOR CROSS-ROW BUSINESS RULES
-- =====================================================================
-- Check of the two rules:
--   Rule 1 (one active session per point) compares a new session with
--          OTHER rows. A CHECK constraint cannot read other rows, so it
--          needs a trigger.
--   Rule 2 (no overlapping reservations per point) also compares rows,
--          so it needs a trigger.
-- Assumption used (to confirm with the project rules): only Pending and
-- Confirmed reservations block a time slot. Cancelled ones do not.
--
-- Triggers in this section:
--   trg_session_before_insert  : rule 1 on new sessions
--   trg_session_before_update  : rule 1 when a session becomes Ongoing
--   trg_reservation_before_insert : rule 2 on new reservations
--   trg_reservation_before_update : rule 2 when a reservation changes
--
-- Note: MySQL triggers are not fully safe for two users inserting at the
-- same moment. This is acceptable for a student project and is stated
-- in the viva notes.

DELIMITER $$

-- 5.1 Session insert: block a second ongoing session on the same point,
--     and block a session on a point that is in Maintenance or Offline.
DROP TRIGGER IF EXISTS trg_session_before_insert $$
CREATE TRIGGER trg_session_before_insert
BEFORE INSERT ON ChargingSession
FOR EACH ROW
BEGIN
    DECLARE v_point_status VARCHAR(20);

    IF NEW.SessionStatus = 'Ongoing' THEN
        SELECT CurrentStatus INTO v_point_status
        FROM ChargingPoint
        WHERE PointID = NEW.PointID;

        IF v_point_status IN ('Maintenance', 'Offline') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Charging point is under maintenance or offline';
        END IF;

        IF EXISTS (SELECT 1 FROM ChargingSession
                   WHERE PointID = NEW.PointID AND SessionStatus = 'Ongoing') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Another session is already active on this charging point';
        END IF;
    END IF;
END $$

-- 5.2 Session update: the same checks when a session is changed to
--     Ongoing, or moved to another point while Ongoing.
DROP TRIGGER IF EXISTS trg_session_before_update $$
CREATE TRIGGER trg_session_before_update
BEFORE UPDATE ON ChargingSession
FOR EACH ROW
BEGIN
    DECLARE v_point_status VARCHAR(20);

    IF NEW.SessionStatus = 'Ongoing'
       AND (OLD.SessionStatus <> 'Ongoing' OR OLD.PointID <> NEW.PointID) THEN

        SELECT CurrentStatus INTO v_point_status
        FROM ChargingPoint
        WHERE PointID = NEW.PointID;

        IF v_point_status IN ('Maintenance', 'Offline') THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Charging point is under maintenance or offline';
        END IF;

        IF EXISTS (SELECT 1 FROM ChargingSession
                   WHERE PointID = NEW.PointID
                     AND SessionStatus = 'Ongoing'
                     AND SessionID <> NEW.SessionID) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Another session is already active on this charging point';
        END IF;
    END IF;
END $$

-- 5.3 Reservation insert: a new Pending/Confirmed booking must not overlap
--     another Pending/Confirmed booking on the same point.
--     Two periods overlap when start1 < end2 AND end1 > start2.
DROP TRIGGER IF EXISTS trg_reservation_before_insert $$
CREATE TRIGGER trg_reservation_before_insert
BEFORE INSERT ON Reservation
FOR EACH ROW
BEGIN
    IF NEW.ReservationStatus IN ('Pending', 'Confirmed') AND EXISTS (
        SELECT 1 FROM Reservation r
        WHERE r.PointID = NEW.PointID
          AND r.ReservationStatus IN ('Pending', 'Confirmed')
          AND r.ScheduledStartTime < NEW.ScheduledEndTime
          AND r.ScheduledEndTime   > NEW.ScheduledStartTime
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation overlaps an existing reservation on this charging point';
    END IF;
END $$

-- 5.4 Reservation update: the same overlap check, ignoring the row itself.
DROP TRIGGER IF EXISTS trg_reservation_before_update $$
CREATE TRIGGER trg_reservation_before_update
BEFORE UPDATE ON Reservation
FOR EACH ROW
BEGIN
    IF NEW.ReservationStatus IN ('Pending', 'Confirmed') AND EXISTS (
        SELECT 1 FROM Reservation r
        WHERE r.PointID = NEW.PointID
          AND r.ReservationID <> NEW.ReservationID
          AND r.ReservationStatus IN ('Pending', 'Confirmed')
          AND r.ScheduledStartTime < NEW.ScheduledEndTime
          AND r.ScheduledEndTime   > NEW.ScheduledStartTime
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation overlaps an existing reservation on this charging point';
    END IF;
END $$

DELIMITER ;

-- Check that the four triggers exist:
SHOW TRIGGERS FROM EVChargingNetwork;

-- ---------------------------------------------------------------------
-- 5.5 TRIGGER TESTS
-- ---------------------------------------------------------------------

-- TR1. Second ONGOING session on point 1 (session 7 is already ongoing there).
--      EXPECTED: FAIL, "Another session is already active on this charging point".
-- TEST: INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, SessionStatus)
--       VALUES (1, 1, 1, 1, '2026-11-06 19:00:00', 'Ongoing');

-- TR2. Ongoing session on point 5 (status Maintenance).
--      EXPECTED: FAIL, "Charging point is under maintenance or offline".
-- TEST: INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, SessionStatus)
--       VALUES (1, 1, 5, 1, '2026-11-06 19:00:00', 'Ongoing');

-- TR3. Ongoing session on point 2 (no other ongoing session there).
--      EXPECTED: SUCCEED. Then the test row is removed again.
INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, SessionStatus)
VALUES (1, 1, 2, 1, '2026-11-06 19:00:00', 'Ongoing');
SELECT SessionID, PointID, SessionStatus FROM ChargingSession WHERE PointID = 2 AND SessionStatus = 'Ongoing';
-- Mark it Completed (UPDATE trigger: not Ongoing any more, so it is allowed).
UPDATE ChargingSession SET SessionStatus = 'Completed', EndTime = '2026-11-06 19:30:00',
       EnergyDelivered = 5.000, EndMeterReading = 905.000
WHERE PointID = 2 AND SessionStatus = 'Ongoing' AND StartTime = '2026-11-06 19:00:00';
-- Remove the test session (no payment refers to it):
DELETE FROM ChargingSession WHERE PointID = 2 AND StartTime = '2026-11-06 19:00:00';

-- TR4. New Confirmed reservation on point 2 from 09:15 to 09:45 on 15 Oct.
--      It overlaps reservation 1 (09:00-10:00, Confirmed).
--      EXPECTED: FAIL, "Reservation overlaps an existing reservation ...".
-- TEST: INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus)
--       VALUES (3, 2, '2026-10-15 09:15:00', '2026-10-15 09:45:00', 'Confirmed');

-- TR5. New Pending reservation on point 2 from 12:00 to 13:00 on 15 Oct.
--      No overlap with reservations 1 (09-10) or 2 (10:30-11:30).
--      EXPECTED: SUCCEED.
INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus)
VALUES (3, 2, '2026-10-15 12:00:00', '2026-10-15 13:00:00', 'Pending');
-- Remove the TR5 test row again so the sample data keeps 6 reservations.
DELETE FROM Reservation
WHERE CustomerID = 3 AND PointID = 2 AND ScheduledStartTime = '2026-10-15 12:00:00';

-- TR6. UPDATE: change reservation 2 (Pending, 10:30-11:30) so it overlaps
--      reservation 1 (Confirmed, 09:00-10:00). EXPECTED: FAIL.
-- TEST: UPDATE Reservation SET ScheduledStartTime = '2026-10-15 09:20:00',
--              ScheduledEndTime = '2026-10-15 09:50:00'
--       WHERE ReservationID = 2;

-- TR7. Cancelled reservations do not block a slot. Reservation 6 is
--      Cancelled and overlaps reservation 1. It was inserted in Section 2
--      on purpose, so the successful insert shows the rule works.
SELECT ReservationID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus
FROM Reservation WHERE PointID = 2 ORDER BY ScheduledStartTime;


-- =====================================================================
-- SECTION 6: VERIFICATION QUERIES
-- =====================================================================

-- 6.1 List all tables
SHOW TABLES;

-- 6.2 Structure of each table (one DESCRIBE per table)
DESCRIBE Customer;
DESCRIBE Vehicle;
DESCRIBE StationOperator;
DESCRIBE ChargingStation;
DESCRIBE ChargingPoint;
DESCRIBE Tariff;
DESCRIBE TariffPeakHours;
DESCRIBE ChargingSession;
DESCRIBE Payment;
DESCRIBE Reservation;
DESCRIBE Technician;
DESCRIBE TechnicianCertification;
DESCRIBE MaintenanceRecord;

-- 6.3 Full content of each table
SELECT * FROM Customer;
SELECT * FROM StationOperator;
SELECT * FROM Technician;
SELECT * FROM Tariff;
SELECT * FROM TariffPeakHours;
SELECT * FROM Vehicle;
SELECT * FROM ChargingStation;
SELECT * FROM ChargingPoint;
SELECT * FROM TechnicianCertification;
SELECT * FROM ChargingSession;
SELECT * FROM Payment;
SELECT * FROM Reservation;
SELECT * FROM MaintenanceRecord;

-- 6.4 Foreign-key list from the data dictionary (should show 14 foreign
--     key columns across the 13 tables).
SELECT TABLE_NAME, COLUMN_NAME, CONSTRAINT_NAME, REFERENCED_TABLE_NAME, REFERENCED_COLUMN_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'EVChargingNetwork' AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME, CONSTRAINT_NAME;

-- 6.5 Orphan check: sessions whose point does not exist (should return 0 rows)
SELECT cs.SessionID FROM ChargingSession cs
LEFT JOIN ChargingPoint p ON p.PointID = cs.PointID
WHERE p.PointID IS NULL;

-- 6.6 Trigger check: list the triggers on each table
SELECT TRIGGER_NAME, EVENT_MANIPULATION, EVENT_OBJECT_TABLE, ACTION_TIMING
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'EVChargingNetwork'
ORDER BY EVENT_OBJECT_TABLE, TRIGGER_NAME;

-- 6.7 Ongoing sessions per point (must be 0 or 1 for every point)
SELECT PointID, COUNT(*) AS OngoingSessions
FROM ChargingSession
WHERE SessionStatus = 'Ongoing'
GROUP BY PointID;

-- 6.8 Overlapping active reservations per point (should return 0 rows)
SELECT a.ReservationID AS Res1, b.ReservationID AS Res2, a.PointID
FROM Reservation a
JOIN Reservation b ON a.PointID = b.PointID AND a.ReservationID < b.ReservationID
WHERE a.ReservationStatus IN ('Pending','Confirmed')
  AND b.ReservationStatus IN ('Pending','Confirmed')
  AND a.ScheduledStartTime < b.ScheduledEndTime
  AND a.ScheduledEndTime   > b.ScheduledStartTime;


-- =====================================================================
-- SECTION 7: CONSTRAINT AND TRIGGER EVIDENCE (Phase 3)
-- Run each failing statement ALONE: select it and press Ctrl+Shift+Enter.
-- The error in the Output panel is the expected result.
-- =====================================================================

-- E1. Duplicate email. Step 1 (returns 1 row), step 2 (ERROR 1062), step 3 (returns 1).
SELECT CustomerID, FirstName, LastName, Email FROM Customer WHERE Email = 'aarav.sharma@mail.com';
INSERT INTO Customer (FirstName, LastName, Email, RegistrationDate)
VALUES ('Test', 'Duplicate', 'aarav.sharma@mail.com', '2026-11-08');
SELECT COUNT(*) AS RowsWithThisEmail FROM Customer WHERE Email = 'aarav.sharma@mail.com';

-- E2. Duplicate VIN. EXPECTED: ERROR 1062, duplicate entry for key 'vehicle.VIN'.
INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model)
VALUES (2, 'MA3EYDE32LU000001', 'DL9ZZ9999', 'Test Model');

-- E3. Invalid foreign key (customer 999 does not exist). EXPECTED: ERROR 1452.
INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model)
VALUES (999, 'MA3EYDE32LU000099', 'DL9ZZ9998', 'Test Model');

-- E4. Negative battery capacity. EXPECTED: ERROR 3819 (chk_vehicle_battery).
INSERT INTO Vehicle (CustomerID, VIN, LicensePlate, Model, BatteryCapacity)
VALUES (2, 'MA3EYDE32LU000098', 'DL9ZZ9997', 'Test Model', -5.00);

-- E5. Duplicate point name at station 1. EXPECTED: ERROR 1062 (uq_point_name_per_station).
INSERT INTO ChargingPoint (StationID, PointName, PowerRating, ConnectorType)
VALUES (1, 'CH1-A01', 30.00, 'CCS2');

-- E6. Trigger TR1: second ongoing session at point 1 (session 7 is ongoing).
-- EXPECTED: ERROR 1644 (SQLSTATE 45000), "Another session is already active on this charging point".
INSERT INTO ChargingSession (CustomerID, VehicleID, PointID, TariffID, StartTime, SessionStatus)
VALUES (1, 1, 1, 1, '2026-11-06 19:00:00', 'Ongoing');

-- E7. Trigger TR4: confirmed reservation overlapping reservation 1 at point 2.
-- EXPECTED: ERROR 1644, "Reservation overlaps an existing reservation on this charging point".
INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus)
VALUES (3, 2, '2026-10-15 09:15:00', '2026-10-15 09:45:00', 'Confirmed');

-- E8. The four Phase 3 triggers exist. EXPECTED: 4 rows.
SHOW TRIGGERS FROM EVChargingNetwork;

-- E9. Trigger TR6: UPDATE that makes reservation 2 overlap reservation 1.
-- EXPECTED: ERROR 1644, the same overlap message.
UPDATE Reservation SET ScheduledStartTime = '2026-10-15 09:20:00', ScheduledEndTime = '2026-10-15 09:50:00'
WHERE ReservationID = 2;

-- E10. Negative payment for session 8 (no payment yet). EXPECTED: ERROR 3819 (chk_payment_amount).
-- Run this BEFORE Section 9 is run, because the Section 9 trigger changes the result.
INSERT INTO Payment (SessionID, Amount, PaymentMethod) VALUES (8, -10.00, 'UPI');

-- Section 7 verification: indexes and column details of Customer.
SHOW INDEX FROM Customer;
DESCRIBE Customer;


-- =====================================================================
-- SECTION 8: FOURTH EVALUATION - MYSQL STORED PROGRAMS
-- 8 programs: 2 cursor procedures, 2 procedures (IN/OUT), 2 functions,
-- 2 triggers. Creating them does not run them; Section 9 does.
-- Run this whole section once (Ctrl+Shift+Enter on the section).
-- =====================================================================
USE EVChargingNetwork;

-- ##### PROGRAM 1 START: sp_customer_charging_summary (cursor)
-- Walks through every customer one at a time with a cursor, counts the
-- customer's charging sessions and adds up the energy they used.
DROP PROCEDURE IF EXISTS sp_customer_charging_summary;
DELIMITER $$
CREATE PROCEDURE sp_customer_charging_summary (OUT p_total_customers INT)
BEGIN
    DECLARE v_done        INT DEFAULT 0;
    DECLARE v_customer_id INT;
    DECLARE v_name        VARCHAR(101);
    DECLARE v_sessions    INT;
    DECLARE v_energy      DECIMAL(12,3);

    DECLARE cur_customers CURSOR FOR
        SELECT CustomerID, CONCAT(FirstName, ' ', LastName)
        FROM Customer
        ORDER BY CustomerID;

    -- NOT FOUND means the cursor has no more rows: stop the loop.
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    -- Any other error: remove the temporary table and return -1.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        DROP TEMPORARY TABLE IF EXISTS tmp_customer_summary;
        SET p_total_customers = -1;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_customer_summary;
    CREATE TEMPORARY TABLE tmp_customer_summary (
        CustomerID      INT,
        CustomerName    VARCHAR(101),
        SessionsStarted INT,
        TotalEnergy_kWh DECIMAL(12,3)
    );

    SET p_total_customers = 0;
    OPEN cur_customers;

    read_loop: LOOP
        FETCH cur_customers INTO v_customer_id, v_name;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        -- COALESCE turns a NULL total (no sessions) into 0.
        SELECT COUNT(*), COALESCE(SUM(EnergyDelivered), 0)
        INTO v_sessions, v_energy
        FROM ChargingSession
        WHERE CustomerID = v_customer_id;

        INSERT INTO tmp_customer_summary
        VALUES (v_customer_id, v_name, v_sessions, v_energy);

        SET p_total_customers = p_total_customers + 1;
    END LOOP read_loop;

    CLOSE cur_customers;

    SELECT * FROM tmp_customer_summary ORDER BY CustomerID;
END $$
DELIMITER ;
-- ##### PROGRAM 1 END

-- ##### PROGRAM 2 START: sp_maintenance_due_report (cursor)
-- Walks through charging points one at a time and lists the points whose
-- last inspection is older than p_months months. Points with no inspection
-- date are not listed.
DROP PROCEDURE IF EXISTS sp_maintenance_due_report;
DELIMITER $$
CREATE PROCEDURE sp_maintenance_due_report (IN p_months INT, OUT p_due_count INT)
BEGIN
    DECLARE v_done       INT DEFAULT 0;
    DECLARE v_point_id   INT;
    DECLARE v_point_name VARCHAR(50);
    DECLARE v_station    VARCHAR(100);
    DECLARE v_last       DATE;
    DECLARE v_cutoff     DATE;

    DECLARE cur_points CURSOR FOR
        SELECT p.PointID, p.PointName, s.StationName, p.LastInspectionDate
        FROM ChargingPoint p
        JOIN ChargingStation s ON s.StationID = p.StationID
        WHERE p.LastInspectionDate < v_cutoff
        ORDER BY p.LastInspectionDate, p.PointID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    -- Any error (including the interval check below): return -1.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        DROP TEMPORARY TABLE IF EXISTS tmp_due_points;
        SET p_due_count = -1;
    END;

    IF p_months IS NULL OR p_months < 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Interval must be at least 1 month';
    END IF;

    SET v_cutoff = CURDATE() - INTERVAL p_months MONTH;

    DROP TEMPORARY TABLE IF EXISTS tmp_due_points;
    CREATE TEMPORARY TABLE tmp_due_points (
        PointID            INT,
        PointName          VARCHAR(50),
        StationName        VARCHAR(100),
        LastInspectionDate DATE
    );

    SET p_due_count = 0;
    OPEN cur_points;

    read_loop: LOOP
        FETCH cur_points INTO v_point_id, v_point_name, v_station, v_last;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        INSERT INTO tmp_due_points
        VALUES (v_point_id, v_point_name, v_station, v_last);

        SET p_due_count = p_due_count + 1;
    END LOOP read_loop;

    CLOSE cur_points;

    SELECT * FROM tmp_due_points;
END $$
DELIMITER ;
-- ##### PROGRAM 2 END

-- ##### PROGRAM 3 START: sp_create_reservation (IN/OUT parameters)
-- Checks that the customer and point exist, then inserts the reservation.
-- Overlap and the 15-minute / 30-day window are checked by the triggers,
-- so the procedure does not repeat those rules.
DROP PROCEDURE IF EXISTS sp_create_reservation;
DELIMITER $$
CREATE PROCEDURE sp_create_reservation (
    IN  p_customer_id    INT,
    IN  p_point_id       INT,
    IN  p_start          DATETIME,
    IN  p_end            DATETIME,
    OUT p_reservation_id INT,
    OUT p_message        VARCHAR(255)
)
BEGIN
    DECLARE v_count INT DEFAULT 0;
    DECLARE v_error TEXT;

    -- Any error, including a trigger SIGNAL: undo the work and report it.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
        ROLLBACK;
        SET p_reservation_id = NULL;
        SET p_message = CONCAT('Reservation not created: ', v_error);
    END;

    SET p_reservation_id = NULL;
    SET p_message = '';

    START TRANSACTION;

    SELECT COUNT(*) INTO v_count FROM Customer WHERE CustomerID = p_customer_id;
    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Customer does not exist';
    END IF;

    SELECT COUNT(*) INTO v_count FROM ChargingPoint WHERE PointID = p_point_id;
    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Charging point does not exist';
    END IF;

    INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime, ReservationStatus)
    VALUES (p_customer_id, p_point_id, p_start, p_end, 'Pending');

    SET p_reservation_id = LAST_INSERT_ID();
    COMMIT;
    SET p_message = CONCAT('Reservation ', p_reservation_id, ' created');
END $$
DELIMITER ;
-- ##### PROGRAM 3 END

-- ##### PROGRAM 4 START: sp_close_charging_session (IN/OUT parameters)
-- Closes an ongoing session: sets the end time, the energy used and the
-- status Completed. Only sessions that are currently Ongoing can be closed.
DROP PROCEDURE IF EXISTS sp_close_charging_session;
DELIMITER $$
CREATE PROCEDURE sp_close_charging_session (
    IN  p_session_id INT,
    IN  p_end_time   DATETIME,
    IN  p_energy     DECIMAL(10,3),
    OUT p_message    VARCHAR(255)
)
BEGIN
    DECLARE v_status  VARCHAR(20);
    DECLARE v_missing INT DEFAULT 0;
    DECLARE v_error   TEXT;

    -- SELECT INTO with no row raises NOT FOUND: remember it, do not stop.
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_missing = 1;

    -- Any other error: undo the work and report it.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
        ROLLBACK;
        SET p_message = CONCAT('Session not closed: ', v_error);
    END;

    START TRANSACTION;

    SELECT SessionStatus INTO v_status
    FROM ChargingSession
    WHERE SessionID = p_session_id
    FOR UPDATE;

    IF v_missing = 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session does not exist';
    END IF;

    IF v_status <> 'Ongoing' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session is not ongoing';
    END IF;

    UPDATE ChargingSession
    SET EndTime = p_end_time,
        EnergyDelivered = p_energy,
        SessionStatus = 'Completed'
    WHERE SessionID = p_session_id;

    COMMIT;
    SET p_message = CONCAT('Session ', p_session_id, ' closed');
END $$
DELIMITER ;
-- ##### PROGRAM 4 END

-- ##### PROGRAM 5 START: fn_session_duration_minutes (function)
-- Returns the number of minutes between the start and end of a session.
DROP FUNCTION IF EXISTS fn_session_duration_minutes;
DELIMITER $$
CREATE FUNCTION fn_session_duration_minutes (p_start DATETIME, p_end DATETIME)
RETURNS INT
DETERMINISTIC
BEGIN
    -- No start or end time: there is no duration to calculate.
    IF p_start IS NULL OR p_end IS NULL THEN
        RETURN NULL;
    END IF;

    -- An end before the start is invalid data: stop with an error.
    IF p_end < p_start THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'End time cannot be before start time';
    END IF;

    RETURN TIMESTAMPDIFF(MINUTE, p_start, p_end);
END $$
DELIMITER ;
-- ##### PROGRAM 5 END

-- ##### PROGRAM 6 START: fn_charging_cost (function)
-- Charging cost = EnergyDelivered x PricePerUnit + FixedFee (from the tariff).
DROP FUNCTION IF EXISTS fn_charging_cost;
DELIMITER $$
CREATE FUNCTION fn_charging_cost (p_session_id INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_count  INT DEFAULT 0;
    DECLARE v_energy DECIMAL(10,3);
    DECLARE v_price  DECIMAL(10,2);
    DECLARE v_fixed  DECIMAL(10,2);

    SELECT COUNT(*) INTO v_count FROM ChargingSession WHERE SessionID = p_session_id;
    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session does not exist';
    END IF;

    SELECT cs.EnergyDelivered, t.PricePerUnit, t.FixedFee
    INTO v_energy, v_price, v_fixed
    FROM ChargingSession cs
    JOIN Tariff t ON t.TariffID = cs.TariffID
    WHERE cs.SessionID = p_session_id;

    IF v_energy IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Session has no energy value yet';
    END IF;

    RETURN ROUND(v_energy * v_price + v_fixed, 2);
END $$
DELIMITER ;
-- ##### PROGRAM 6 END

-- ##### PROGRAM 7 START: trg_payment_check_amount (BEFORE INSERT trigger)
-- Automatically checks every new payment before it is saved:
--   a) the session must exist,
--   b) the session must be Completed,
--   c) the amount must not be more than the charging cost.
DROP TRIGGER IF EXISTS trg_payment_check_amount;
DELIMITER $$
CREATE TRIGGER trg_payment_check_amount
BEFORE INSERT ON Payment
FOR EACH ROW
BEGIN
    DECLARE v_count  INT DEFAULT 0;
    DECLARE v_status VARCHAR(20);
    DECLARE v_cost   DECIMAL(10,2);

    SELECT COUNT(*) INTO v_count FROM ChargingSession WHERE SessionID = NEW.SessionID;
    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment refers to a session that does not exist';
    END IF;

    SELECT SessionStatus INTO v_status FROM ChargingSession WHERE SessionID = NEW.SessionID;
    IF v_status <> 'Completed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A payment can only be recorded for a completed session';
    END IF;

    SET v_cost = fn_charging_cost(NEW.SessionID);
    IF NEW.Amount > v_cost THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment amount is more than the charging cost';
    END IF;
END $$
DELIMITER ;
-- ##### PROGRAM 7 END

-- ##### PROGRAM 8 START: trg_reservation_check_advance (BEFORE INSERT trigger)
-- Automatically checks every new reservation: it must start at least
-- 15 minutes from now and at most 30 days ahead (Phase 2 constraint).
DROP TRIGGER IF EXISTS trg_reservation_check_advance;
DELIMITER $$
CREATE TRIGGER trg_reservation_check_advance
BEFORE INSERT ON Reservation
FOR EACH ROW
BEGIN
    IF NEW.ScheduledStartTime < NOW() + INTERVAL 15 MINUTE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation must start at least 15 minutes from now';
    END IF;

    IF NEW.ScheduledStartTime > NOW() + INTERVAL 30 DAY THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation cannot be more than 30 days in advance';
    END IF;
END $$
DELIMITER ;
-- ##### PROGRAM 8 END

-- =====================================================================
-- SECTION 9: FOURTH EVALUATION - TESTS
-- Blocks marked RUN ALONE return an error by design: run them one at a
-- time, select the statement and press Ctrl+Shift+Enter.
-- Blocks without that note are successful calls and can run together.
-- =====================================================================
USE EVChargingNetwork;

-- P1. Customer charging summary (cursor). Expected: 6 customers, Aarav 2 sessions
-- 40.500 kWh, Karan and Meera 0 sessions (before Program 4 is run).
CALL sp_customer_charging_summary(@total_customers);
SELECT @total_customers AS TotalCustomers;

-- P2. Maintenance due report (cursor), 3-month interval. Expected: 3 points on 8 Nov 2026.
CALL sp_maintenance_due_report(3, @due_count);
SELECT @due_count AS DuePoints;

-- P2 error check (interval 0): returns -1. Expected: ErrorCode -1.
CALL sp_maintenance_due_report(0, @bad_count);
SELECT @bad_count AS ErrorCode;

-- P3 success: reservation tomorrow at point 4. Expected: "Reservation <next ID> created".
CALL sp_create_reservation(2, 4, DATE_ADD(NOW(), INTERVAL 1 DAY),
     DATE_ADD(NOW(), INTERVAL 1 DAY) + INTERVAL 1 HOUR, @rid, @msg);
SELECT @rid AS NewReservationID, @msg AS Message;

-- P3 overlap check (returns a message, no SQL error). Expected: "...overlaps an existing reservation...".
CALL sp_create_reservation(3, 4, DATE_ADD(NOW(), INTERVAL 1 DAY) + INTERVAL 30 MINUTE,
     DATE_ADD(NOW(), INTERVAL 1 DAY) + INTERVAL 90 MINUTE, @rid2, @msg2);
SELECT @rid2 AS NewReservationID, @msg2 AS Message;

-- P3 unknown customer (returns a message). Expected: "Customer does not exist".
CALL sp_create_reservation(99, 4, DATE_ADD(NOW(), INTERVAL 2 DAY),
     DATE_ADD(NOW(), INTERVAL 2 DAY) + INTERVAL 1 HOUR, @rid3, @msg3);
SELECT @rid3 AS NewReservationID, @msg3 AS Message;

-- P4 success: close session 7. Expected: "Session 7 closed".
-- Note: session 7 is used by trigger test E6 above, so run E6 first.
CALL sp_close_charging_session(7, '2026-11-06 19:00:00', 12.500, @m1);
SELECT @m1 AS Message;

-- P4 failure (returns a message): session 1 is already completed.
-- Expected: "Session not closed: Session is not ongoing".
CALL sp_close_charging_session(1, '2026-10-01 08:15:00', 18.500, @m2);
SELECT @m2 AS Message;

-- P5 duration. Expected: 45 (session 1, 07:30 to 08:15).
SELECT fn_session_duration_minutes('2026-10-01 07:30:00', '2026-10-01 08:15:00') AS DurationMinutes;

-- P5 NULL end time. Expected: NULL.
SELECT fn_session_duration_minutes('2026-11-06 18:00:00', NULL) AS DurationMinutes;

-- P5 error: end before start. RUN ALONE. Expected: ERROR 1644 "End time cannot be before start time".
SELECT fn_session_duration_minutes('2026-10-01 08:15:00', '2026-10-01 07:30:00') AS DurationMinutes;

-- P6 cost. Expected: 231.25 (session 1) and 416.00 (session 2).
SELECT fn_charging_cost(1) AS ChargingCost_Session1, fn_charging_cost(2) AS ChargingCost_Session2;

-- P6 session 7 after Program 4 has closed it: 12.500 x 12.50 = 156.25.
-- (Before Program 4 this returns ERROR 1644 "Session has no energy value yet".)
SELECT fn_charging_cost(7) AS ChargingCost_Session7;

-- P7 success: correct payment for session 6 (30 kWh x 12.50 = 375.00). Expected: 1 row inserted.
INSERT INTO Payment (SessionID, Amount, PaymentMethod) VALUES (6, 375.00, 'UPI');

-- P7 failure: amount above the cost. RUN ALONE. Expected: ERROR 1644 "Payment amount is more than the charging cost".
-- (Run it before the success insert above, because session 6 gets a payment at that point.)
-- INSERT INTO Payment (SessionID, Amount, PaymentMethod) VALUES (6, 400.00, 'UPI');

-- P7 failure: session 8 is Interrupted. RUN ALONE. Expected: ERROR 1644 "A payment can only be recorded for a completed session".
-- INSERT INTO Payment (SessionID, Amount, PaymentMethod) VALUES (8, 50.00, 'UPI');

-- P8 success: starts in 2 days. Expected: 1 row inserted.
INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime)
VALUES (2, 6, NOW() + INTERVAL 2 DAY, NOW() + INTERVAL 2 DAY + INTERVAL 1 HOUR);

-- P8 failure: starts in 5 minutes. RUN ALONE. Expected: ERROR 1644 "Reservation must start at least 15 minutes from now".
-- INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime)
-- VALUES (2, 6, NOW() + INTERVAL 5 MINUTE, NOW() + INTERVAL 65 MINUTE);

-- P8 failure: starts in 40 days. RUN ALONE. Expected: ERROR 1644 "Reservation cannot be more than 30 days in advance".
-- INSERT INTO Reservation (CustomerID, PointID, ScheduledStartTime, ScheduledEndTime)
-- VALUES (2, 6, NOW() + INTERVAL 40 DAY, NOW() + INTERVAL 40 DAY + INTERVAL 1 HOUR);

-- Final check: all triggers, including the four Fourth Evaluation triggers.
SELECT TRIGGER_NAME, EVENT_MANIPULATION, EVENT_OBJECT_TABLE, ACTION_TIMING
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'EVChargingNetwork'
ORDER BY EVENT_OBJECT_TABLE, TRIGGER_NAME;

-- END OF FILE



