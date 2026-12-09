
export function visibleUsers(users, status) {
  return users.filter(user => !status || user.status === status);
}
export function registrationDate(value) {
  if (typeof value !== 'string' || !value.trim()) return 'Not available';
  const date = new Date(value);
  if (!Number.isFinite(date.getTime())) return 'Not available';
  return new Intl.DateTimeFormat('en-MY', {day:'2-digit',month:'short',year:'numeric',timeZone:'Asia/Kuala_Lumpur'}).format(date);
}
export function confirmation(user) {
  const deactivate = user.status === 'active';
  return {
    status: deactivate ? 'inactive' : 'active',
    title: deactivate ? 'Deactivate User Account?' : 'Activate User Account?',
    message: deactivate ?
      'This user will lose access to protected ReceiptScan application features. Existing receipts will not be deleted.' :
      'This user will regain access to protected application features, subject to other account requirements.'
  };
}
