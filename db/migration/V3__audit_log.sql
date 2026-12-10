-- Audit log append-only (lihat dokumen 05, 5.7).

CREATE TABLE audit_log (
  id           BINARY(16)   NOT NULL,
  actor_id     BINARY(16)   NULL,
  action       VARCHAR(100) NOT NULL,
  entity       VARCHAR(100) NOT NULL,
  entity_id    VARCHAR(100) NULL,
  before_json  JSON         NULL,
  after_json   JSON         NULL,
  ip_address   VARCHAR(45)  NULL,
  trace_id     VARCHAR(64)  NULL,
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  KEY idx_audit_entity (entity, entity_id, created_at),
  KEY idx_audit_actor (actor_id, created_at),
  KEY idx_audit_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

DELIMITER //

CREATE TRIGGER trg_audit_log_no_update
BEFORE UPDATE ON audit_log
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'audit_log bersifat append-only';
END//

CREATE TRIGGER trg_audit_log_no_delete
BEFORE DELETE ON audit_log
FOR EACH ROW
BEGIN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'audit_log bersifat append-only';
END//

DELIMITER ;
