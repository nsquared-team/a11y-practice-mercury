// Prints the report content as JSON, taken from the site's own data files.
// Fields are picked one by one so that emails, phone numbers, and emergency
// contacts never leave src/data/personnel.js.
import { SITE, EXTRACTION_SERIES } from '../../src/data/ops.js';
import { miningSites } from '../../src/data/sites.js';
import { savedReports } from '../../src/data/reports.js';
import { personnelData, getFullName, availableShifts } from '../../src/data/personnel.js';

const report = (id) => {
  const { name, description, schedule, lastRun } = savedReports.find((r) => r.id === id);
  // lastRun is a UTC calendar date, so never format it in local time.
  return { id, name, description, schedule, date: lastRun.toISOString().slice(0, 10) };
};

console.log(JSON.stringify({
  org: SITE.name,
  colony: SITE.colony,
  extraction: {
    ...report('RPT-001'),
    series: EXTRACTION_SERIES,
    sites: miningSites.map((s) => ({
      id: s.id,
      name: s.name,
      location: s.location,
      mineral: s.mineralType,
      rate: s.extractionRate,
      status: s.status,
      crew: s.personnelCount,
      target: s.dailyTarget,
      progress: s.dailyProgress,
    })),
  },
  personnel: {
    ...report('RPT-003'),
    shifts: availableShifts.map((shift) => ({
      name: shift,
      people: personnelData.filter((p) => p.shift === shift).map((p) => ({
        name: getFullName(p),
        role: p.role,
        certifications: p.certifications.map((c) => ({ name: c.name, status: c.status })),
      })),
    })),
  },
}));
