
ALTER TABLE "incidents"
ADD COLUMN "reported_by_id" UUID;

CREATE INDEX "incidents_reported_by_id_idx"
ON "incidents"("reported_by_id");

ALTER TABLE "incidents"
ADD CONSTRAINT "incidents_reported_by_id_fkey"
FOREIGN KEY ("reported_by_id")
REFERENCES "users"("id")
ON DELETE SET NULL
ON UPDATE CASCADE;
