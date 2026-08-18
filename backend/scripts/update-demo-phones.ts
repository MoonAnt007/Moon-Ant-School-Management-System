import { PrismaClient } from '@prisma/client';

const db = new PrismaClient();

async function main() {
  const teacher = await db.profile.updateMany({
    where: { role: 'teacher', phone: '9845012301' },
    data: { phone: '9000000002' },
  });
  const parent = await db.profile.updateMany({
    where: { role: 'parent', phone: '9558037987' },
    data: { phone: '9000000003' },
  });
  const student = await db.student.updateMany({
    where: { father_phone: '9558037987' },
    data: { father_phone: '9000000003' },
  });
  console.log(`Updated ${teacher.count} teacher profile(s), ${parent.count} parent profile(s), ${student.count} student record(s).`);
}

main().finally(() => db.$disconnect());
