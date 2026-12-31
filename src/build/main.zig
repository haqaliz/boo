//! Build logic for Boo. A single "build.zig" file became far too complex
//! and spaghetti, so this package extracts the build logic into smaller,
//! more manageable pieces.

pub const gtk = @import("gtk.zig");
pub const Config = @import("Config.zig");
pub const GitVersion = @import("GitVersion.zig");

// Artifacts
pub const BooBench = @import("BooBench.zig");
pub const BooDist = @import("BooDist.zig");
pub const BooDocs = @import("BooDocs.zig");
pub const BooExe = @import("BooExe.zig");
pub const BooFrameData = @import("BooFrameData.zig");
pub const BooLib = @import("BooLib.zig");
pub const BooLibVt = @import("BooLibVt.zig");
pub const BooResources = @import("BooResources.zig");
pub const BooI18n = @import("BooI18n.zig");
pub const BooXcodebuild = @import("BooXcodebuild.zig");
pub const BooXCFramework = @import("BooXCFramework.zig");
pub const BooWebdata = @import("BooWebdata.zig");
pub const BooZig = @import("BooZig.zig");
pub const HelpStrings = @import("HelpStrings.zig");
pub const SharedDeps = @import("SharedDeps.zig");
pub const UnicodeTables = @import("UnicodeTables.zig");

// Steps
pub const LibtoolStep = @import("LibtoolStep.zig");
pub const LipoStep = @import("LipoStep.zig");
pub const MetallibStep = @import("MetallibStep.zig");
pub const XCFrameworkStep = @import("XCFrameworkStep.zig");

// Helpers
pub const requireZig = @import("zig.zig").requireZig;
