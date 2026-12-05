const express = require('express');
const router = express.Router();
const claimsController = require('../controllers/claimsController');

router.get('/', claimsController.renderClaimsPage);
router.get('/api/claims', claimsController.getClaimsJson);
router.post('/sync', claimsController.forceSyncClaims);

module.exports = router;