
const { FieldValue, FieldPath } = require('firebase-admin/firestore');
const validUid = value => typeof value === 'string' && value.length > 0 &&
  value.length <= 128 && !/[\/\\\x00-\x1f]/.test(value) && !['.', '..'].includes(value);
const profileView = (uid, data) => ({
  uid, fullName: typeof data.fullName === 'string' ? data.fullName : '',
  email: typeof data.email === 'string' ? data.email : null,
  role: data.role, status: data.status,
  createdAt: data.createdAt && typeof data.createdAt.toDate === 'function' ? data.createdAt.toDate().toISOString() : null
});
function createAdminController(db) {
  const users = db.collection('users');
  const fail = res => res.status(500).json({success: false, message: 'Administrator service unavailable'});
  return {
    me(req, res) {
      const p = profileView(req.user.uid, req.adminProfile);
      delete p.createdAt;
      return res.json({success: true, admin: p});
    },
    async stats(req, res) {
      try {
        const normal = users.where('role', '==', 'user');
        const [total, active, inactive, receipts] = await Promise.all([
          normal.count().get(), normal.where('status', '==', 'active').count().get(),
          normal.where('status', '==', 'inactive').count().get(), db.collection('receipts').count().get()
        ]);
        return res.json({success: true, data: {
          totalUsers: total.data().count, activeUsers: active.data().count,
          inactiveUsers: inactive.data().count, totalReceipts: receipts.data().count
        }});
      } catch (_) { return fail(res); }
    },
    async list(req, res) {
      const {search = '', cursor, limit = '50'} = req.query;
      if (Object.keys(req.query).some(k => !['search', 'cursor', 'limit'].includes(k)) ||
          typeof search !== 'string' || search.length > 150 ||
          typeof limit !== 'string' || !/^(?:[1-9]|[1-9][0-9]|100)$/.test(limit) ||
          (cursor !== undefined && !validUid(cursor))) {
        return res.status(400).json({success: false, message: 'Invalid user query'});
      }
      try {
        let query = users.where('role', '==', 'user').orderBy(FieldPath.documentId()).limit(Number(limit));
        if (cursor) query = query.startAfter(cursor);
        const result = await query.get();
        const keyword = search.trim().toLowerCase();
        const records = result.docs.map(doc => profileView(doc.id, doc.data()));
        const matches = records.filter(p => !keyword || p.fullName.toLowerCase().includes(keyword) ||
          (p.email || '').toLowerCase().includes(keyword));
        return res.json({success: true, users: matches,
          scannedCount: records.length, searchScope: 'page',
          nextCursor: result.docs.length === Number(limit) ? result.docs.at(-1).id : null});
      } catch (_) { return fail(res); }
    },
    async status(req, res) {
      const uid = req.params.uid;
      if (!validUid(uid) || !req.body || Array.isArray(req.body) ||
          Object.keys(req.body).length !== 1 || !['active', 'inactive'].includes(req.body.status)) {
        return res.status(400).json({success: false, message: 'Invalid account status request'});
      }
      if (uid === req.user.uid) return res.status(403).json({success: false, message: 'Cannot modify your own account'});
      try {
        const target = users.doc(uid);
        const outcome = await db.runTransaction(async tx => {
          const actor = await tx.get(users.doc(req.user.uid));
          const doc = await tx.get(target);
          if (!actor.exists || actor.data().role !== 'admin' || actor.data().status !== 'active') return 403;
          if (!doc.exists) return 404;
          if (doc.data().role !== 'user') return 403;
          if (doc.data().status !== req.body.status) tx.update(target, {
            status: req.body.status, updatedAt: FieldValue.serverTimestamp()
          });
          return 200;
        });
        if (outcome !== 200) return res.status(outcome).json({success: false,
          message: outcome === 404 ? 'User account not found' : 'Account modification is not permitted'});
        return res.json({success: true, uid, status: req.body.status});
      } catch (_) { return fail(res); }
    }
  };
}
module.exports = {createAdminController, validUid};
