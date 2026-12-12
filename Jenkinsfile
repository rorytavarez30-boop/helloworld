// Task 5: Check out the code, build the JAR, and push it to Nexus.
//
// One-time Jenkins setup (see README):
//   1. Manage Jenkins > Tools > Maven installations: add one named "Maven3" (Install automatically).
//   2. Manage Jenkins > Credentials: add "Username with password" with ID "nexus-credentials"
//      (your Nexus admin username and password).
//   3. Create the job as "Pipeline script from SCM" pointing at your public GitHub repo.

pipeline {
    agent any

    tools {
        maven 'Maven3'
    }

    environment {
        NEXUS_URL   = 'http://nexus-service:8081'      // K8s service name of Nexus
        NEXUS_REPO  = 'maven-releases'                  // created by Nexus by default
        GROUP_PATH  = 'com/example'
        ARTIFACT_ID = 'helloworld'
        VERSION     = "1.0.${env.BUILD_NUMBER}"         // new version every build
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'git log -1 --oneline'
            }
        }

        stage('Build JAR') {
            steps {
                sh 'mvn -B clean package -DskipTests'
                sh 'ls -lh target/*.jar'
            }
        }

        stage('Archive') {
            steps {
                archiveArtifacts artifacts: 'target/helloworld.jar', fingerprint: true
            }
        }

        stage('Push to Nexus') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'nexus-credentials',
                                                  usernameVariable: 'NEXUS_USER',
                                                  passwordVariable: 'NEXUS_PASS')]) {
                    sh '''
                        TARGET="$NEXUS_URL/repository/$NEXUS_REPO/$GROUP_PATH/$ARTIFACT_ID/$VERSION/$ARTIFACT_ID-$VERSION.jar"
                        echo "Uploading to $TARGET"
                        curl -f -u "$NEXUS_USER:$NEXUS_PASS" --upload-file target/helloworld.jar "$TARGET"
                        echo "Upload complete: $ARTIFACT_ID-$VERSION.jar"
                    '''
                }
            }
        }
    }

    post {
        success { echo "SUCCESS: helloworld-${VERSION}.jar is in Nexus (${NEXUS_REPO})" }
        failure { echo 'Pipeline failed - check the stage logs above.' }
    }
}
