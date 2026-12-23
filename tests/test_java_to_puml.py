from __future__ import annotations

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPT = REPO_ROOT / "bin" / "java-to-puml"


def write_files(root: Path, files: dict[str, str]) -> None:
    for rel_path, content in files.items():
        target = root / rel_path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(content, encoding="utf-8")


def run_cli(*args: str, cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(SCRIPT), *args],
        cwd=str(cwd) if cwd else None,
        capture_output=True,
        text=True,
        check=False,
    )


class JavaToPumlTests(unittest.TestCase):
    def test_iut_header_and_footer(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Main.java": """
                    public class Main {
                        public static void main(String[] args) {}
                    }
                    """
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            lines = proc.stdout.splitlines()
            self.assertEqual(
                lines[:5],
                [
                    "@startuml",
                    "skinparam classAttributeIconSize 0",
                    "skinparam classFontStyle Bold",
                    "skinparam style strictuml",
                    "hide empty members",
                ],
            )
            self.assertEqual(lines[-1], "@enduml")

    def test_primitive_and_container_type_mapping(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Types.java": """
                    import java.util.*;

                    public class Types {
                        private int a;
                        private Integer b;
                        private long c;
                        private Long d;
                        private short e;
                        private Short f;
                        private byte g;
                        private Byte h;
                        private double i;
                        private Double j;
                        private float k;
                        private Float l;
                        private boolean m;
                        private Boolean n;
                        private String o;
                        private char p;
                        private Character q;
                        private List<String> tags;
                        private ArrayList<Double> scores;
                        private Set<Integer> ids;
                        private HashSet<Boolean> flags;
                        private Collection<String> items;
                        private Iterable<Character> letters;
                        private Queue<Long> queue;
                        private Deque<Float> deque;
                        private int[] numbers;
                        private double[][] matrix;
                        private Map<String, Integer> counts;
                    }
                    """
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout
            expected_lines = [
                "  - a : Integer",
                "  - b : Integer",
                "  - c : Integer",
                "  - d : Integer",
                "  - e : Integer",
                "  - f : Integer",
                "  - g : Integer",
                "  - h : Integer",
                "  - i : Real",
                "  - j : Real",
                "  - k : Real",
                "  - l : Real",
                "  - m : Boolean",
                "  - n : Boolean",
                "  - o : String",
                "  - p : String",
                "  - q : String",
                "  - tags : String[*]",
                "  - scores : Real[*]",
                "  - ids : Integer[*]",
                "  - flags : Boolean[*]",
                "  - items : String[*]",
                "  - letters : String[*]",
                "  - queue : Integer[*]",
                "  - deque : Real[*]",
                "  - numbers : Integer[*]",
                "  - matrix : Real[*]",
                "  - counts : Integer[*]",
            ]
            for expected in expected_lines:
                self.assertIn(expected, out)

    def test_visibility_constructors_methods_and_modifiers(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Shape.java": """
                    public abstract class Shape {
                        public static final int DEFAULT_SIZE = 10;
                        private String label;
                        protected double scale;
                        int layer;

                        public Shape(String label, double scale) {
                            this.label = label;
                            this.scale = scale;
                        }

                        protected Shape() {
                            this("", 1.0);
                        }

                        public void reset() {}
                        public String getLabel() { return label; }
                        public static int getDefaultSize() { return DEFAULT_SIZE; }
                        public abstract double area();
                        abstract void paint(int width, int height);
                    }
                    """
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout

            self.assertIn("abstract class Shape <<abstract>> {", out)
            self.assertIn("  + {static} DEFAULT_SIZE : Integer", out)
            self.assertIn("  - label : String", out)
            self.assertIn("  # scale : Real", out)
            self.assertIn("  ~ layer : Integer", out)
            self.assertIn("  + <<create>> Shape(label : String, scale : Real)", out)
            self.assertIn("  # <<create>> Shape()", out)
            self.assertIn("  + reset()", out)
            self.assertNotIn("reset() : void", out)
            self.assertNotIn("Shape() : ", out)
            self.assertIn("  + getLabel() : String", out)
            self.assertIn("  + {static} getDefaultSize() : Integer", out)
            self.assertIn("  + {abstract} area() : Real", out)
            self.assertIn("  ~ {abstract} paint(width : Integer, height : Integer)", out)

    def test_stereotypes_enum_interface_and_record(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Drawable.java": """
                    public interface Drawable {
                        void draw();
                        int getZIndex();
                    }
                    """,
                    "Direction.java": """
                    public enum Direction {
                        NORTH,
                        EAST,
                        SOUTH,
                        WEST;

                        public boolean isHorizontal() {
                            return this == EAST || this == WEST;
                        }
                    }
                    """,
                    "Point.java": """
                    public record Point(int x, int y) implements Drawable {
                        @Override
                        public void draw() {}

                        @Override
                        public int getZIndex() { return 0; }
                    }
                    """,
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout

            self.assertIn("interface Drawable <<interface>> {", out)
            self.assertIn("  + draw()", out)
            self.assertIn("  + getZIndex() : Integer", out)

            self.assertIn("enum Direction <<enumerate>> {", out)
            self.assertIn("  NORTH", out)
            self.assertIn("  EAST", out)
            self.assertIn("  SOUTH", out)
            self.assertIn("  WEST", out)
            self.assertIn("  + isHorizontal() : Boolean", out)

            self.assertIn("class Point {", out)
            self.assertIn("  - x : Integer", out)
            self.assertIn("  - y : Integer", out)
            self.assertIn("Point ..|> Drawable", out)

    def test_project_class_fields_become_relations_not_attributes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Author.java": """
                    public class Author {
                        private String name;
                    }
                    """,
                    "Book.java": """
                    import java.util.List;
                    import java.util.Map;

                    public class Book {
                        private String title;
                        private Author mainAuthor;
                        private List<Author> coAuthors;
                        private Author[] reviewers;
                        private Map<String, Author> editors;
                    }
                    """,
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout

            self.assertIn("  - title : String", out)
            self.assertNotIn("mainAuthor : Author", out)
            self.assertNotIn("coAuthors : Author", out)
            self.assertNotIn("reviewers : Author", out)
            self.assertNotIn("editors : Author", out)

            self.assertIn('Book --> "0..1\\n-mainAuthor" Author', out)
            self.assertIn('Book --> "*\\n-coAuthors" Author', out)
            self.assertIn('Book --> "*\\n-reviewers" Author', out)
            self.assertIn('Book --> "*\\n-editors" Author', out)

    def test_extends_implements_packages_and_deterministic_ordering(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Main.java": """
                    public class Main {
                        public static void main(String[] args) {}
                    }
                    """,
                    "src/zeta/Movable.java": """
                    package zeta;
                    public interface Movable {
                        void move();
                    }
                    """,
                    "src/alpha/Entity.java": """
                    package alpha;
                    public abstract class Entity {
                        protected int id;
                    }
                    """,
                    "src/alpha/Robot.java": """
                    package alpha;
                    import zeta.Movable;
                    public class Robot extends Entity implements Movable {
                        @Override
                        public void move() {}
                    }
                    """,
                    "src/alpha/AlphaBase.java": """
                    package alpha;
                    public class AlphaBase {}
                    """,
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout

            idx_main = out.index("class Main {")
            idx_pkg_alpha = out.index('package "alpha" {')
            idx_pkg_zeta = out.index('package "zeta" {')
            self.assertLess(idx_main, idx_pkg_alpha)
            self.assertLess(idx_pkg_alpha, idx_pkg_zeta)

            idx_alpha_base = out.index("  class AlphaBase {")
            idx_entity = out.index("  abstract class Entity <<abstract>> {")
            idx_robot = out.index("  class Robot {")
            self.assertLess(idx_alpha_base, idx_entity)
            self.assertLess(idx_entity, idx_robot)

            rel_extends = "Robot --|> Entity"
            rel_implements = "Robot ..|> Movable"
            self.assertIn(rel_extends, out)
            self.assertIn(rel_implements, out)
            self.assertLess(out.index(rel_extends), out.index(rel_implements))

            proc2 = run_cli(str(root))
            self.assertEqual(proc.stdout, proc2.stdout)

    def test_ignores_comments_strings_initializers_and_nested_classes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "Tricky.java": r"""
                    // class FakeCommentClass { private int nope; }
                    /*
                     * public interface FakeBlockInterface {
                     *     void ghost();
                     * }
                     */
                    @SuppressWarnings({"unchecked", "rawtypes"})
                    public class Tricky {
                        private String fakeCode = "class NotAClass { private int x; }";
                        private int[] preset = new int[] { 1, 2, 3 };
                        private char brace = '}';

                        static {
                            int ignored = 42;
                        }

                        private static class HiddenInner {
                            private String secret;
                        }

                        @Deprecated
                        public String describe(final int count) {
                            return "count=" + count;
                        }
                    }
                    """
                },
            )
            proc = run_cli(str(root))
            self.assertEqual(proc.returncode, 0, proc.stderr)
            out = proc.stdout

            self.assertIn("class Tricky {", out)
            self.assertIn("  - fakeCode : String", out)
            self.assertIn("  - preset : Integer[*]", out)
            self.assertIn("  - brace : String", out)
            self.assertIn("  + describe(count : Integer) : String", out)
            self.assertNotIn("FakeCommentClass", out)
            self.assertNotIn("FakeBlockInterface", out)
            self.assertNotIn("NotAClass", out)
            self.assertNotIn("HiddenInner", out)
            self.assertNotIn("secret", out)
            self.assertNotIn("ignored", out)

    def test_atomic_output_file_and_include_tests_flag(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            write_files(
                root,
                {
                    "src/App.java": "public class App { private int version; }",
                    "tests/AppTest.java": "public class AppTest { public void testRun() {} }",
                    "test/HelperTest.java": "public class HelperTest {}",
                    "build/Generated.java": "public class Generated {}",
                    "target/Compiled.java": "public class Compiled {}",
                },
            )

            out_file = root / "diagrams" / "out.puml"
            proc_default = run_cli(str(root), "-o", str(out_file))
            self.assertEqual(proc_default.returncode, 0, proc_default.stderr)
            self.assertEqual(proc_default.stdout, "")
            self.assertTrue(out_file.is_file())

            siblings = [p.name for p in out_file.parent.iterdir()]
            self.assertEqual(siblings, ["out.puml"])

            content_default = out_file.read_text(encoding="utf-8")
            self.assertIn("class App {", content_default)
            self.assertNotIn("AppTest", content_default)
            self.assertNotIn("HelperTest", content_default)
            self.assertNotIn("Generated", content_default)
            self.assertNotIn("Compiled", content_default)

            proc_tests = run_cli(str(root), "--include-tests", "-o", str(out_file))
            self.assertEqual(proc_tests.returncode, 0, proc_tests.stderr)
            content_tests = out_file.read_text(encoding="utf-8")
            self.assertIn("class App {", content_tests)
            self.assertIn("class AppTest {", content_tests)
            self.assertIn("class HelperTest {", content_tests)
            self.assertNotIn("Generated", content_tests)
            self.assertNotIn("Compiled", content_tests)

    def test_missing_directory_exits_nonzero(self) -> None:
        proc = run_cli("/nonexistent/java/project/path")
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("directory not found", proc.stderr)


if __name__ == "__main__":
    unittest.main()
