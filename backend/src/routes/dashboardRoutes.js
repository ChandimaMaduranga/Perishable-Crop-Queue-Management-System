const express = require("express");

const dashboardController = require(
  "../controllers/dashboardController"
);

const router = express.Router();

const authenticate = require(
  "../middleware/authenticate"
);

router.use(authenticate);

router.get("/", dashboardController.getDashboard);

module.exports = router;