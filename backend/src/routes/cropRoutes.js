const express = require("express");

const cropController = require(
  "../controllers/cropController"
);

const authenticate = require(
  "../middleware/authenticate"
);

const authorize = require(
  "../middleware/authorize"
);

const router = express.Router();


// All crop endpoints require authentication
router.use(authenticate);

// Authenticated read access
router.get(
  "/",
  cropController.getAllCrops
);

router.get(
  "/next",
  cropController.getNextCrop
);

router.get(
  "/:id",
  cropController.getCropById
);


// FARM MANAGER / ADMIN
router.post(
  "/",
  authorize(
    "ADMIN",
    "FARM_MANAGER"
  ),
  cropController.createCrop
);

router.put(
  "/:id",
  authorize(
    "ADMIN",
    "FARM_MANAGER"
  ),
  cropController.updateCrop
);

router.delete(
  "/:id",
  authorize(
    "ADMIN",
    "FARM_MANAGER"
  ),
  cropController.deleteCrop
);

module.exports = router;