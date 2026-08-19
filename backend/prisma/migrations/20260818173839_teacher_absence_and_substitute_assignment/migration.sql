-- CreateEnum
CREATE TYPE "AssignmentStatus" AS ENUM ('active', 'cancelled', 'no_substitute_found');

-- CreateTable
CREATE TABLE "teacher_absences" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "school_id" UUID NOT NULL,
    "teacher_id" UUID NOT NULL,
    "from_date" DATE NOT NULL,
    "to_date" DATE NOT NULL,
    "reason" TEXT NOT NULL,
    "status" "LeaveStatus" NOT NULL DEFAULT 'pending',
    "requested_by" UUID NOT NULL,
    "reviewed_by" UUID,
    "reviewed_at" TIMESTAMPTZ,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "teacher_absences_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "attendance_assignments" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "school_id" UUID NOT NULL,
    "class_id" UUID NOT NULL,
    "assignment_date" DATE NOT NULL,
    "regular_teacher_id" UUID NOT NULL,
    "substitute_teacher_id" UUID,
    "teacher_absence_id" UUID NOT NULL,
    "timetable_slot_id" UUID,
    "assignment_method" TEXT NOT NULL DEFAULT 'auto',
    "status" "AssignmentStatus" NOT NULL DEFAULT 'active',
    "assigned_by" UUID,
    "created_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "attendance_assignments_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "teacher_absences_school_id_teacher_id_idx" ON "teacher_absences"("school_id", "teacher_id");

-- CreateIndex
CREATE INDEX "teacher_absences_school_id_status_idx" ON "teacher_absences"("school_id", "status");

-- CreateIndex
CREATE INDEX "attendance_assignments_school_id_assignment_date_idx" ON "attendance_assignments"("school_id", "assignment_date");

-- CreateIndex
CREATE INDEX "attendance_assignments_substitute_teacher_id_assignment_dat_idx" ON "attendance_assignments"("substitute_teacher_id", "assignment_date");

-- CreateIndex
CREATE UNIQUE INDEX "attendance_assignments_class_id_assignment_date_key" ON "attendance_assignments"("class_id", "assignment_date");

-- AddForeignKey
ALTER TABLE "teacher_absences" ADD CONSTRAINT "teacher_absences_school_id_fkey" FOREIGN KEY ("school_id") REFERENCES "schools"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "teacher_absences" ADD CONSTRAINT "teacher_absences_teacher_id_fkey" FOREIGN KEY ("teacher_id") REFERENCES "profiles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "teacher_absences" ADD CONSTRAINT "teacher_absences_requested_by_fkey" FOREIGN KEY ("requested_by") REFERENCES "profiles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "teacher_absences" ADD CONSTRAINT "teacher_absences_reviewed_by_fkey" FOREIGN KEY ("reviewed_by") REFERENCES "profiles"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_school_id_fkey" FOREIGN KEY ("school_id") REFERENCES "schools"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_class_id_fkey" FOREIGN KEY ("class_id") REFERENCES "classes"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_regular_teacher_id_fkey" FOREIGN KEY ("regular_teacher_id") REFERENCES "profiles"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_substitute_teacher_id_fkey" FOREIGN KEY ("substitute_teacher_id") REFERENCES "profiles"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_teacher_absence_id_fkey" FOREIGN KEY ("teacher_absence_id") REFERENCES "teacher_absences"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_timetable_slot_id_fkey" FOREIGN KEY ("timetable_slot_id") REFERENCES "timetable_slots"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "attendance_assignments" ADD CONSTRAINT "attendance_assignments_assigned_by_fkey" FOREIGN KEY ("assigned_by") REFERENCES "profiles"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- Hand-written (not expressible in schema.prisma, same convention as the
-- set_updated_at() triggers appended to the init migration): stops the same
-- teacher being an ACTIVE substitute for two different classes at the same
-- period on the same day. Only enforced when a timetable_slot_id anchor was
-- resolved by the selection algorithm — see substituteAssignment.ts and the
-- AttendanceAssignment model comment for the accepted gap when it's null.
CREATE UNIQUE INDEX "attendance_assignments_active_slot_uniq"
  ON "attendance_assignments" ("substitute_teacher_id", "assignment_date", "timetable_slot_id")
  WHERE "status" = 'active' AND "timetable_slot_id" IS NOT NULL;
