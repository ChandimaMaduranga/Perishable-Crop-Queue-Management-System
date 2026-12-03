const express = require("express");
const cors = require("cors");
const pool = require("./config/db");

const cropRoutes = require("./routes/cropRoutes");

const distributionRoutes = require(
  "./routes/distributionRoutes"
);

const dashboardRoutes = require(
  "./routes/dashboardRoutes"
);

const errorHandler = require(
  "./middleware/errorHandler"
);

const app = express();

app.use(cors());
app.use(express.json());

app.get("/", (req, res) => {
  res.json({
    application:
      "Perishable Crop Queue Management System",
    developers: ["Chandima", "Nikarsan"],
  });
});

app.get("/api/health", async (req, res) => {
  res.set("Cache-Control", "no-store");

  try {
    await pool.execute("SELECT 1");

    return res.status(200).json({
      success: true,
      status: "OK",
      database: "OK",
    });
  } catch (error) {
    return res.status(503).json({
      success: false,
      status: "UNAVAILABLE",
      database: "UNAVAILABLE",
    });
  }
});



const authRoutes = require(
  "./routes/authRoutes"
);

const userRoutes = require(
  "./routes/userRoutes"
);

app.use(
  "/api/auth",
  authRoutes
);

app.use(
  "/api/users",
  userRoutes
);

app.use("/api/crops", cropRoutes);

app.use(
  "/api/distributions",
  distributionRoutes
);

app.use(
  "/api/dashboard",
  dashboardRoutes
);

app.use(errorHandler);

module.exports = app;
