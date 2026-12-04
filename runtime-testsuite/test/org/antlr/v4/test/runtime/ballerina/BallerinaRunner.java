/*
 * Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
 * Use of this file is governed by the BSD 3-clause license that
 * can be found in the LICENSE.txt file in the project root.
 */

package org.antlr.v4.test.runtime.ballerina;

import org.antlr.v4.test.runtime.Processor;
import org.antlr.v4.test.runtime.ProcessorResult;
import org.antlr.v4.test.runtime.RunOptions;
import org.antlr.v4.test.runtime.RuntimeRunner;
import org.antlr.v4.test.runtime.states.CompiledState;
import org.antlr.v4.test.runtime.states.ExecutedState;
import org.antlr.v4.test.runtime.states.GeneratedState;

import java.io.File;
import java.io.IOException;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

import static org.antlr.v4.test.runtime.FileUtils.deleteDirectory;
import static org.antlr.v4.test.runtime.FileUtils.mkdir;
import static org.antlr.v4.test.runtime.FileUtils.writeFile;
import static org.antlr.v4.test.runtime.RuntimeTestUtils.joinLines;

public class BallerinaRunner extends RuntimeRunner {
	private static final Pattern VERSION_LINE = Pattern.compile("(?m)^version\\s*=\\s*\"([^\"]+)\"");
	private static final Pattern DIST_LINE = Pattern.compile("(?m)^distribution\\s*=\\s*\"([^\"]+)\"");
	private static final Pattern ERROR_LINE = Pattern.compile("(?m)^error:\\s");
	private static final Pattern DIGITS = Pattern.compile("\\d+");
	private static final AtomicInteger PKG_COUNTER = new AtomicInteger(0);
	private static final Semaphore BUILD_SLOTS = new Semaphore(resolveBuildSlots());

	private static volatile String balExecutable;
	private static volatile String jreJavaExecutable;
	private static volatile String cachedRuntimeVersion;
	private static volatile String cachedDistribution;

	private final String pkgName = "testpkg_" + PKG_COUNTER.incrementAndGet();

	@Override
	public String getLanguage() {
		return "Ballerina";
	}

	@Override
	protected String getExtension() {
		return "bal";
	}

	@Override
	protected void initRuntime(RunOptions runOptions) throws Exception {
		balExecutable = resolveBalExecutable();
		jreJavaExecutable = resolveBundledJava(balExecutable);

		String runtimeDir = getRuntimePath();
		String runtimeToml = new String(Files.readAllBytes(Paths.get(runtimeDir, "Ballerina.toml")), StandardCharsets.UTF_8);
		cachedRuntimeVersion = matchRequired(VERSION_LINE, runtimeToml, "version");
		cachedDistribution = matchRequired(DIST_LINE, runtimeToml, "distribution");

		String cacheDir = getCachePath();
		mkdir(cacheDir);
		Path lockFile = Paths.get(cacheDir, "init.lock");
		try (FileChannel lockChannel = FileChannel.open(lockFile, StandardOpenOption.CREATE, StandardOpenOption.WRITE);
			 FileLock ignoredLock = lockChannel.lock()) {
			Path balaPath = Paths.get(runtimeDir, "target", "bala", "antlr-antlr4-any-" + cachedRuntimeVersion + ".bala");
			Files.deleteIfExists(balaPath);

			ProcessorResult packRes = runBal(new String[]{balExecutable, "pack"}, runtimeDir);
			if (hasBalErrors(packRes) || !Files.isRegularFile(balaPath)) {
				throw new Exception("bal pack failed in " + runtimeDir + ":\n" + joinLines(packRes.output, packRes.errors));
			}

			ProcessorResult pushRes = runBal(new String[]{balExecutable, "push", "--repository=local"}, runtimeDir);
			if (hasBalErrors(pushRes)) {
				throw new Exception("bal push --repository=local failed in " + runtimeDir + ":\n" + joinLines(pushRes.output, pushRes.errors));
			}

			// Warm the local repository's compiled BIR/jar cache once, single-threaded, in a
			// fresh per-JVM warmup directory so `bal build` always recompiles antlr/antlr4 from
			// the freshly pushed bala. Without this, concurrent test builds race to write
			// ~/.ballerina/repositories/local/cache-*/antlr/antlr4/.../antlr-antlr4-*.jar.
			Path warmupPath = Paths.get(cacheDir, "warmup-" + UUID.randomUUID().toString().substring(0, 8));
			String warmupDir = warmupPath.toString();
			try {
				mkdir(warmupDir);
				writeFile(warmupDir, "Ballerina.toml", makeBallerinaToml("warmup"));
				writeFile(warmupDir, "main.bal", "import antlr/antlr4 as antlr;\npublic function main() { _ = antlr:TokenEOF; }\n");
				ProcessorResult warmRes = runBal(new String[]{balExecutable, "build", "--offline"}, warmupDir);
				Path warmJar = warmupPath.resolve("target").resolve("bin").resolve("warmup.jar");
				if (hasBalErrors(warmRes) || !Files.isRegularFile(warmJar)) {
					throw new Exception("Ballerina BIR warmup build failed in " + warmupDir + ":\n" + joinLines(warmRes.output, warmRes.errors));
				}
			} finally {
				if (Files.exists(warmupPath)) {
					try {
						deleteDirectory(warmupPath.toFile());
					} catch (IOException ignored) {
					}
				}
			}
		}
	}

	private static String makeBallerinaToml(String name) {
		return "[package]\n" +
			"org = \"antlrtest\"\n" +
			"name = \"" + name + "\"\n" +
			"version = \"0.1.0\"\n" +
			"distribution = \"" + cachedDistribution + "\"\n\n" +
			"[[dependency]]\n" +
			"org = \"antlr\"\n" +
			"name = \"antlr4\"\n" +
			"version = \"" + cachedRuntimeVersion + "\"\n" +
			"repository = \"local\"\n";
	}

	@Override
	protected CompiledState compile(RunOptions runOptions, GeneratedState generatedState) {
		Exception ex = null;
		boolean acquired = false;
		try {
			String tempDir = getTempDirPath();
			writeFile(tempDir, "Ballerina.toml", makeBallerinaToml(pkgName));
			BUILD_SLOTS.acquire();
			acquired = true;
			ProcessorResult res = runBal(new String[]{balExecutable, "build", "--offline"}, tempDir);
			Path jarPath = Paths.get(tempDir, "target", "bin", pkgName + ".jar");
			if (hasBalErrors(res) || !Files.isRegularFile(jarPath)) {
				ex = new Exception("bal build --offline failed:\n" + joinLines(res.output, res.errors));
			}
		} catch (Exception e) {
			ex = e;
		} finally {
			if (acquired) {
				BUILD_SLOTS.release();
			}
		}
		return new CompiledState(generatedState, ex);
	}

	@Override
	protected ExecutedState execute(RunOptions runOptions, CompiledState compiledState) {
		String output = null;
		String errors = null;
		Exception exception = null;
		try {
			String jarRel = Paths.get("target", "bin", pkgName + ".jar").toString();
			String[] args = new String[]{
				jreJavaExecutable,
				"-Dstdout.encoding=UTF-8",
				"-Dstderr.encoding=UTF-8",
				"-jar",
				jarRel,
				InputFileName
			};
			ProcessorResult result = Processor.run(args, getTempDirPath(), getExecEnvironment());
			output = result.output;
			errors = result.errors;
		} catch (InterruptedException | IOException e) {
			exception = e;
		}
		return new ExecutedState(compiledState, output, errors, exception);
	}

	private ProcessorResult runBal(String[] cmd, String workDir) throws InterruptedException, IOException {
		// Use throwOnNonZeroErrorCode = false so E33 output inspection produces one consistent error.
		return new Processor(cmd, workDir, getExecEnvironment(), false).start();
	}

	private static int resolveBuildSlots() {
		String prop = System.getProperty("antlr-ballerina-jobs");
		if (prop != null && !prop.trim().isEmpty()) {
			try {
				int jobs = Integer.parseInt(prop.trim());
				if (jobs > 0) {
					return jobs;
				}
			} catch (NumberFormatException ignored) {
			}
		}
		return Math.min(8, Math.max(2, Runtime.getRuntime().availableProcessors() / 2));
	}

	private static boolean hasBalErrors(ProcessorResult res) {
		if (res.exitCode != 0) {
			return true;
		}
		String combined = joinLines(res.output, res.errors);
		return combined.contains("ERROR [")
			|| ERROR_LINE.matcher(combined).find()
			|| combined.contains("ballerina: ");
	}

	private static String matchRequired(Pattern p, String text, String field) throws Exception {
		Matcher m = p.matcher(text);
		if (!m.find()) {
			throw new Exception("Missing '" + field + "' in runtime/Ballerina/Ballerina.toml");
		}
		return m.group(1);
	}

	private static boolean isWindows() {
		return System.getProperty("os.name", "").toLowerCase(Locale.ROOT).contains("win");
	}

	private static String resolveBalExecutable() throws Exception {
		boolean win = isWindows();
		String override = System.getProperty("antlr-ballerina-exec");
		if (override != null && !override.isEmpty()) {
			Path overridePath = Paths.get(override);
			if (Files.isRegularFile(overridePath) || override.indexOf(File.separatorChar) >= 0 || override.indexOf('/') >= 0) {
				return overridePath.toAbsolutePath().toString();
			}
			String found = findOnPath(win ? new String[]{override, override + ".bat", override + ".exe", override + ".cmd"} : new String[]{override});
			if (found != null) {
				return found;
			}
			return override;
		}
		String[] candidates = win ? new String[]{"bal.bat", "bal.exe", "bal.cmd", "bal"} : new String[]{"bal"};
		String found = findOnPath(candidates);
		if (found != null) {
			return found;
		}
		throw new Exception("Cannot locate 'bal' on PATH (set -Dantlr-ballerina-exec=<path> to override)");
	}

	private static String findOnPath(String[] candidates) {
		String pathEnv = System.getenv("PATH");
		if (pathEnv == null) {
			return null;
		}
		for (String rawDir : pathEnv.split(Pattern.quote(File.pathSeparator))) {
			String dir = rawDir.trim();
			if (dir.length() >= 2 && dir.startsWith("\"") && dir.endsWith("\"")) {
				dir = dir.substring(1, dir.length() - 1);
			}
			if (dir.isEmpty()) {
				continue;
			}
			for (String name : candidates) {
				try {
					Path p = Paths.get(dir, name);
					if (Files.isRegularFile(p)) {
						return p.toAbsolutePath().toString();
					}
				} catch (Exception ignored) {
				}
			}
		}
		return null;
	}

	private static int compareJdkVersionsDesc(Path a, Path b) {
		List<Integer> va = extractVersionNumbers(a.getFileName().toString());
		List<Integer> vb = extractVersionNumbers(b.getFileName().toString());
		int len = Math.max(va.size(), vb.size());
		for (int i = 0; i < len; i++) {
			int na = i < va.size() ? va.get(i) : 0;
			int nb = i < vb.size() ? vb.get(i) : 0;
			if (na != nb) {
				return Integer.compare(nb, na);
			}
		}
		return b.getFileName().toString().compareTo(a.getFileName().toString());
	}

	private static List<Integer> extractVersionNumbers(String name) {
		List<Integer> nums = new ArrayList<>();
		Matcher m = DIGITS.matcher(name);
		while (m.find()) {
			try {
				nums.add(Integer.parseInt(m.group()));
			} catch (NumberFormatException ignored) {
			}
		}
		return nums;
	}

	private static String resolveBundledJava(String balExec) throws Exception {
		boolean win = isWindows();
		String javaBin = win ? "java.exe" : "java";
		Path balPath = Paths.get(balExec);
		try {
			balPath = balPath.toRealPath();
		} catch (IOException ignored) {
		}
		// Layout: <BallerinaRoot>/bin/bal(.bat) and
		// <BallerinaRoot>/dependencies/jdk-*/[Contents/Home/]bin/java(.exe)
		Path root = balPath.getParent() != null ? balPath.getParent().getParent() : null;
		if (root != null) {
			Path deps = root.resolve("dependencies");
			if (Files.isDirectory(deps)) {
				try (Stream<Path> entries = Files.list(deps)) {
					List<Path> jdks = entries
						.filter(Files::isDirectory)
						.filter(p -> p.getFileName().toString().startsWith("jdk-"))
						.sorted(BallerinaRunner::compareJdkVersionsDesc)
						.collect(Collectors.toList());
					for (Path jdk : jdks) {
						Path macCandidate = jdk.resolve("Contents").resolve("Home").resolve("bin").resolve(javaBin);
						if (Files.isRegularFile(macCandidate)) {
							return macCandidate.toAbsolutePath().toString();
						}
						Path candidate = jdk.resolve("bin").resolve(javaBin);
						if (Files.isRegularFile(candidate)) {
							return candidate.toAbsolutePath().toString();
						}
					}
				}
			}
		}
		String javaHome = System.getenv("JAVA_HOME");
		if (javaHome != null && !javaHome.isEmpty()) {
			Path fallback = Paths.get(javaHome, "bin", javaBin);
			if (Files.isRegularFile(fallback)) {
				return fallback.toAbsolutePath().toString();
			}
		}
		throw new Exception("Cannot locate Ballerina bundled JRE relative to " + balExec);
	}
}
